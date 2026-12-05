//! Probe: can this GPU's Vulkan driver read pages of a pagefile-backed Windows section
//! (CreateFileMapping + MapViewOfFile, the way QEMU can allocate shared guest RAM on Windows)
//! through VK_EXT_external_memory_host?
//!
//! For each case it imports a view as VkDeviceMemory, copies it on the GPU into an ordinary
//! buffer, reads that back and compares with the pattern written through the CPU mapping.
use ash::vk;
use std::ffi::c_void;
use std::ptr::null;
use windows_sys::Win32::Foundation::{CloseHandle, GetLastError, INVALID_HANDLE_VALUE};
use windows_sys::Win32::System::Memory::*;

const SIZE: usize = 64 << 20; // 64 MiB "guest RAM"
const PAGE_16K: usize = 16 << 10;

fn pattern(i: usize) -> u32 {
    (i as u32).wrapping_mul(2654435761) ^ 0xA5A5_5A5A
}

struct Gpu {
    _entry: ash::Entry,
    instance: ash::Instance,
    device: ash::Device,
    pdev: vk::PhysicalDevice,
    queue: vk::Queue,
    pool: vk::CommandPool,
}

unsafe fn gpu() -> Gpu {
    let entry = ash::Entry::load().expect("Vulkan loader");
    let app = vk::ApplicationInfo::default().api_version(vk::API_VERSION_1_2);
    let instance = entry
        .create_instance(&vk::InstanceCreateInfo::default().application_info(&app), None)
        .expect("instance");
    let pdevs = instance.enumerate_physical_devices().unwrap();
    // Prefer a discrete GPU.
    let pdev = *pdevs
        .iter()
        .find(|p| {
            instance.get_physical_device_properties(**p).device_type
                == vk::PhysicalDeviceType::DISCRETE_GPU
        })
        .unwrap_or(&pdevs[0]);
    let props = instance.get_physical_device_properties(pdev);
    let name = std::ffi::CStr::from_ptr(props.device_name.as_ptr()).to_string_lossy();
    println!("device: {name}, driver {:#x}", props.driver_version);
    let qf = instance
        .get_physical_device_queue_family_properties(pdev)
        .iter()
        .position(|q| q.queue_flags.contains(vk::QueueFlags::GRAPHICS))
        .unwrap() as u32;
    let prio = [1.0f32];
    let qci = [vk::DeviceQueueCreateInfo::default().queue_family_index(qf).queue_priorities(&prio)];
    let exts = [
        ash::ext::external_memory_host::NAME.as_ptr(),
        ash::khr::external_memory::NAME.as_ptr(),
    ];
    let device = instance
        .create_device(
            pdev,
            &vk::DeviceCreateInfo::default().queue_create_infos(&qci).enabled_extension_names(&exts),
            None,
        )
        .expect("device with VK_EXT_external_memory_host");
    let queue = device.get_device_queue(qf, 0);
    let pool = device
        .create_command_pool(&vk::CommandPoolCreateInfo::default().queue_family_index(qf), None)
        .unwrap();
    let mut host = vk::PhysicalDeviceExternalMemoryHostPropertiesEXT::default();
    let mut p2 = vk::PhysicalDeviceProperties2::default().push_next(&mut host);
    instance.get_physical_device_properties2(pdev, &mut p2);
    println!("minImportedHostPointerAlignment: {:#x}", host.min_imported_host_pointer_alignment);
    Gpu { _entry: entry, instance, device, pdev, queue, pool }
}

unsafe fn mem_type(g: &Gpu, bits: u32, want: vk::MemoryPropertyFlags) -> Option<u32> {
    let mp = g.instance.get_physical_device_memory_properties(g.pdev);
    (0..mp.memory_type_count)
        .find(|i| bits & (1 << i) != 0 && mp.memory_types[*i as usize].property_flags.contains(want))
}

/// Imports [ptr, ptr+len) and checks the GPU reads `expect_base..` words from it.
unsafe fn try_import(g: &Gpu, label: &str, ptr: *mut c_void, len: usize, first_word: usize) {
    let d = &g.device;
    let ext = ash::ext::external_memory_host::Device::new(&g.instance, d);
    let ht = vk::ExternalMemoryHandleTypeFlags::HOST_ALLOCATION_EXT;
    let mut hp = vk::MemoryHostPointerPropertiesEXT::default();
    let r = (ext.fp().get_memory_host_pointer_properties_ext)(d.handle(), ht, ptr, &mut hp);
    if let Err(e) = r.result() {
        println!("{label}: FAIL get_memory_host_pointer_properties: {e:?}");
        return;
    }
    let mut ext_ci = vk::ExternalMemoryBufferCreateInfo::default().handle_types(ht);
    let src = d
        .create_buffer(
            &vk::BufferCreateInfo::default()
                .size(len as u64)
                .usage(vk::BufferUsageFlags::TRANSFER_SRC | vk::BufferUsageFlags::TRANSFER_DST)
                .push_next(&mut ext_ci),
            None,
        )
        .unwrap();
    let req = d.get_buffer_memory_requirements(src);
    let Some(ti) = mem_type(g, hp.memory_type_bits & req.memory_type_bits, vk::MemoryPropertyFlags::empty())
    else {
        println!("{label}: FAIL no memory type (host bits {:#x}, buffer bits {:#x})", hp.memory_type_bits, req.memory_type_bits);
        return;
    };
    let mut imp = vk::ImportMemoryHostPointerInfoEXT::default().handle_type(ht).host_pointer(ptr);
    let t0 = std::time::Instant::now();
    let mem = match d.allocate_memory(
        &vk::MemoryAllocateInfo::default().allocation_size(len as u64).memory_type_index(ti).push_next(&mut imp),
        None,
    ) {
        Ok(m) => m,
        Err(e) => {
            println!("{label}: FAIL allocate_memory (import): {e:?}");
            d.destroy_buffer(src, None);
            return;
        }
    };
    let import_ms = t0.elapsed().as_secs_f64() * 1e3;
    if let Err(e) = d.bind_buffer_memory(src, mem, 0) {
        println!("{label}: FAIL bind: {e:?}");
        return;
    }
    // Destination: ordinary host-visible buffer.
    let dst = d
        .create_buffer(
            &vk::BufferCreateInfo::default().size(len as u64).usage(vk::BufferUsageFlags::TRANSFER_DST),
            None,
        )
        .unwrap();
    let dreq = d.get_buffer_memory_requirements(dst);
    let dti = mem_type(
        g,
        dreq.memory_type_bits,
        vk::MemoryPropertyFlags::HOST_VISIBLE | vk::MemoryPropertyFlags::HOST_COHERENT,
    )
    .unwrap();
    let dmem = d
        .allocate_memory(&vk::MemoryAllocateInfo::default().allocation_size(dreq.size).memory_type_index(dti), None)
        .unwrap();
    d.bind_buffer_memory(dst, dmem, 0).unwrap();
    let cb = d
        .allocate_command_buffers(
            &vk::CommandBufferAllocateInfo::default().command_pool(g.pool).command_buffer_count(1),
        )
        .unwrap()[0];
    d.begin_command_buffer(cb, &vk::CommandBufferBeginInfo::default()).unwrap();
    d.cmd_copy_buffer(cb, src, dst, &[vk::BufferCopy { src_offset: 0, dst_offset: 0, size: len as u64 }]);
    d.end_command_buffer(cb).unwrap();
    let cbs = [cb];
    let t1 = std::time::Instant::now();
    d.queue_submit(g.queue, &[vk::SubmitInfo::default().command_buffers(&cbs)], vk::Fence::null()).unwrap();
    d.queue_wait_idle(g.queue).unwrap();
    let copy_ms = t1.elapsed().as_secs_f64() * 1e3;
    let p = d.map_memory(dmem, 0, len as u64, vk::MemoryMapFlags::empty()).unwrap() as *const u32;
    let words = len / 4;
    let bad = (0..words).filter(|i| *p.add(*i) != pattern(first_word + i)).count();
    println!(
        "{label}: {} (type {ti}, import {import_ms:.2} ms, GPU copy of {} MiB {copy_ms:.2} ms, {bad} bad words)",
        if bad == 0 { "OK" } else { "MISMATCH" },
        len >> 20
    );
    d.unmap_memory(dmem);
    d.free_command_buffers(g.pool, &cbs);
    d.destroy_buffer(dst, None);
    d.free_memory(dmem, None);
    d.destroy_buffer(src, None);
    d.free_memory(mem, None);
}

/// Import only (no copy): Ok(ms) or the Vulkan error.
unsafe fn import_only(g: &Gpu, ptr: *mut u8, len: usize) -> Result<f64, vk::Result> {
    let d = &g.device;
    let ext = ash::ext::external_memory_host::Device::new(&g.instance, d);
    let ht = vk::ExternalMemoryHandleTypeFlags::HOST_ALLOCATION_EXT;
    let mut hp = vk::MemoryHostPointerPropertiesEXT::default();
    (ext.fp().get_memory_host_pointer_properties_ext)(d.handle(), ht, ptr as _, &mut hp).result()?;
    let ti = mem_type(g, hp.memory_type_bits, vk::MemoryPropertyFlags::empty()).ok_or(vk::Result::ERROR_UNKNOWN)?;
    let mut imp = vk::ImportMemoryHostPointerInfoEXT::default().handle_type(ht).host_pointer(ptr as _);
    let t = std::time::Instant::now();
    let m = d.allocate_memory(
        &vk::MemoryAllocateInfo::default().allocation_size(len as u64).memory_type_index(ti).push_next(&mut imp),
        None,
    )?;
    let ms = t.elapsed().as_secs_f64() * 1e3;
    d.free_memory(m, None);
    Ok(ms)
}

unsafe fn section(len: usize) -> *mut c_void {
    let h = CreateFileMappingW(INVALID_HANDLE_VALUE, null(), PAGE_READWRITE | SEC_COMMIT, (len >> 32) as u32, len as u32, null());
    assert!(!h.is_null(), "CreateFileMapping: {}", GetLastError());
    h
}
unsafe fn view(h: *mut c_void, access: u32, off: usize, len: usize) -> *mut u8 {
    let p = MapViewOfFile(h, access, (off >> 32) as u32, off as u32, len).Value as *mut u8;
    assert!(!p.is_null(), "MapViewOfFile: {}", GetLastError());
    p
}
unsafe fn fill(p: *mut u8, len: usize, first_word: usize) {
    for i in 0..len / 4 {
        *(p as *mut u32).add(i) = pattern(first_word + i);
    }
}
unsafe fn touch_read(p: *mut u8, len: usize) {
    let mut s = 0u8;
    for o in (0..len).step_by(4096) {
        s = s.wrapping_add(std::ptr::read_volatile(p.add(o)));
    }
    std::hint::black_box(s);
}

/// One case per process: earlier imports in a process change later results on this driver.
fn main() {
    let case = std::env::args().nth(1).unwrap_or_default();
    const N: usize = 16 << 20;
    unsafe {
        let g = gpu();
        let h = section(SIZE);
        match case.as_str() {
            // First view, every page written through it, then imported and read by the GPU.
            "first-written" => {
                let v = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(v, SIZE, 0);
                try_import(&g, &case, v as _, SIZE, 0);
                try_import(&g, "first-written 16K page", v.add(8 << 20) as _, PAGE_16K, (8 << 20) / 4);
                try_import(&g, "first-written 4K page at +0x3000", v.add((20 << 20) + 0x3000) as _, 4096, ((20 << 20) + 0x3000) / 4);
            }
            // First view, never touched (demand-zero pages).
            "first-untouched" => {
                let v = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                println!("{case}: {:?}", import_only(&g, v, N));
            }
            "first-read-touched" => {
                let v = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                touch_read(v, N);
                println!("{case}: {:?}", import_only(&g, v, N));
            }
            // Written through view A; imported through a second read-write view B, untouched.
            "second-untouched" => {
                let a = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(a, SIZE, 0);
                let b = view(h, FILE_MAP_ALL_ACCESS, 32 << 20, N);
                try_import(&g, &case, b as _, N, (32 << 20) / 4);
            }
            "second-read-touched" => {
                let a = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(a, SIZE, 0);
                let b = view(h, FILE_MAP_ALL_ACCESS, 32 << 20, N);
                touch_read(b, N);
                try_import(&g, &case, b as _, N, (32 << 20) / 4);
            }
            "second-written" => {
                let a = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                let b = view(h, FILE_MAP_ALL_ACCESS, 32 << 20, N);
                fill(a, SIZE, 0);
                fill(b, N, (32 << 20) / 4);
                try_import(&g, &case, b as _, N, (32 << 20) / 4);
            }
            // Read-only view of pages written through another view.
            "readonly" => {
                let a = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(a, SIZE, 0);
                let r = view(h, FILE_MAP_READ, 16 << 20, N);
                touch_read(r, N);
                try_import(&g, &case, r as _, N, (16 << 20) / 4);
            }
            // After a refused read-only import: do later read-write imports still work?
            "after-readonly" => {
                let a = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(a, SIZE, 0);
                let r = view(h, FILE_MAP_READ, 16 << 20, N);
                println!("{case}: read-only import {:?}", import_only(&g, r, N));
                let b = view(h, FILE_MAP_ALL_ACCESS, 32 << 20, N);
                println!("{case}: then new rw view {:?}", import_only(&g, b, N));
                println!("{case}: then new rw view again {:?}", import_only(&g, b, N));
                println!("{case}: then first view {:?}", import_only(&g, a, N));
                let c = view(h, FILE_MAP_ALL_ACCESS, 48 << 20, N);
                println!("{case}: then another new rw view {:?}", import_only(&g, c, N));
            }
            // A read-only view exists but is never imported: do read-write imports work?
            "readonly-mapped-only" => {
                let a = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(a, SIZE, 0);
                let r = view(h, FILE_MAP_READ, 16 << 20, N);
                touch_read(r, N);
                println!("{case}: first view (overlaps the read-only view) {:?}", import_only(&g, a.add(16 << 20), N));
                let b = view(h, FILE_MAP_ALL_ACCESS, 16 << 20, N);
                println!("{case}: new rw view of the same pages {:?}", import_only(&g, b, N));
            }
            // Control: ordinary private memory.
            "virtualalloc" => {
                let v = VirtualAlloc(null(), SIZE, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE) as *mut u8;
                fill(v, SIZE, 0);
                try_import(&g, &case, v as _, SIZE, 0);
            }
            // Many imports and frees in a row: does a quota or deferred release show up?
            "repeat" => {
                let v = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(v, SIZE, 0);
                let mut ok = 0;
                let mut first_fail = None;
                for i in 0..2000 {
                    match import_only(&g, v.add((i % 4) * N), N) {
                        Ok(_) => ok += 1,
                        Err(e) => {
                            first_fail.get_or_insert((i, e));
                        }
                    }
                }
                println!("{case}: {ok}/2000 imports of 16 MiB ok, first failure {first_fail:?}");
            }
            // Many small imports alive at once (a renderer keeps one per guest surface).
            "many-live" => {
                let v = view(h, FILE_MAP_ALL_ACCESS, 0, SIZE);
                fill(v, SIZE, 0);
                let d = &g.device;
                let ext = ash::ext::external_memory_host::Device::new(&g.instance, d);
                let ht = vk::ExternalMemoryHandleTypeFlags::HOST_ALLOCATION_EXT;
                let mut hp = vk::MemoryHostPointerPropertiesEXT::default();
                let _ = (ext.fp().get_memory_host_pointer_properties_ext)(d.handle(), ht, v as _, &mut hp);
                let ti = mem_type(&g, hp.memory_type_bits, vk::MemoryPropertyFlags::empty()).unwrap();
                let mut live = Vec::new();
                let mut fail = None;
                for i in 0..4096usize {
                    let p = v.add(i * PAGE_16K);
                    let mut imp = vk::ImportMemoryHostPointerInfoEXT::default().handle_type(ht).host_pointer(p as _);
                    match d.allocate_memory(&vk::MemoryAllocateInfo::default().allocation_size(PAGE_16K as u64).memory_type_index(ti).push_next(&mut imp), None) {
                        Ok(m) => live.push(m),
                        Err(e) => {
                            fail = Some((i, e));
                            break;
                        }
                    }
                }
                println!("{case}: {} live 16 KiB imports, first failure {fail:?}", live.len());
            }
            _ => println!("cases: first-written first-untouched first-read-touched second-untouched second-read-touched second-written readonly after-readonly readonly-mapped-only virtualalloc repeat many-live"),
        }
    }
}
