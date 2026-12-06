# Task: a userspace virtio-vsock device for this QEMU tree, usable on a Windows host

You are in a QEMU 10.1-based tree (`D:\github\vphone-windows\_work\qemu-vphone`, already patched and
built for native Windows with MSYS2 CLANG64; build dir `build/`). The guest is iOS (machine
`vresearch101`, PCI bus present). On Linux the guest's daemon is reached through `vhost-vsock-pci`
(kernel vhost). Windows has no vhost, so write a **self-contained userspace virtio-vsock device**:
QEMU itself implements the device side of the virtio-vsock protocol and bridges each stream to a
host TCP connection.

## Required behaviour

- New file `hw/virtio/virtio-vsock-user.c` (+ `-pci` wrapper, either same file or
  `virtio-vsock-user-pci.c`), device type name **`virtio-vsock-user-pci`** (virtio device id 19,
  VIRTIO_ID_VSOCK; three virtqueues rx, tx, event; config = 64-bit guest_cid). Feature bits: none
  beyond VIRTIO_F_VERSION_1 (stream sockets only, no SEQPACKET).
- Properties: `guest-cid` (uint64, default 3), `host-port` (uint16, default 0 = disabled),
  `host-addr` (string, default "127.0.0.1").
- Host side: listen on `host-addr:host-port` (TCP). For each accepted connection, read one text
  line `CONNECT <guest_port>\n` (Firecracker's hybrid-vsock convention). Then open a virtio-vsock
  stream to the guest: send VIRTIO_VSOCK_OP_REQUEST from (src_cid = 2 host, src_port = a fresh
  ephemeral port >= 1024*1024... any unique u32) to (dst_cid = guest-cid, dst_port = guest_port).
  On OP_RESPONSE reply to the TCP client with `OK <src_port>\n` and from then on relay bytes both
  ways (OP_RW). On OP_RST, or a timeout of 10 s without response, close the TCP connection (no OK
  line). When the TCP side closes, send OP_SHUTDOWN (both flags) then OP_RST; when the guest sends
  OP_SHUTDOWN/OP_RST, close the TCP side after flushing.
- Credit: implement buf_alloc/fwd_cnt properly in both directions. Advertise a host buf_alloc of
  1 MiB; send OP_CREDIT_UPDATE when the guest has consumed a meaningful part (e.g. >= half) of the
  window, and answer OP_CREDIT_REQUEST. Respect the guest's peer credit when sending host→guest
  data: when out of credit, stop reading from the TCP socket and send one OP_CREDIT_REQUEST; resume
  on the guest's CREDIT_UPDATE. (Known guest quirk: iOS only sends a credit update when its 512 KiB
  window is nearly full, so never assume more credit than advertised.)
- Guest-initiated connections (guest sends OP_REQUEST to host CID 2): answer OP_RST. Unknown
  connections: OP_RST as the spec says.
- rx queue backpressure: if the guest has no rx buffers, queue packets and continue from the rx
  virtqueue's handler when buffers arrive. Packets may span several descriptors: use
  iov_to_buf/iov_from_buf, not a single-buffer assumption. Header is 44 bytes, little-endian.
- Threading: everything runs on the main loop under the BQL. Use QEMU's portable socket layer
  (`QIOChannelSocket`, `QIONetListener`, `qio_channel_add_watch`, non-blocking), NOT raw POSIX
  calls: this must compile on Windows (and still on Linux).
- No migration support needed: mark the device unmigratable (`vmstate` with `.unmigratable = 1`).
- Wire it into `hw/virtio/meson.build` and Kconfig (`CONFIG_VIRTIO_VSOCK_USER`, default y when
  VIRTIO_PCI) so it is built for `aarch64-softmmu` on every host.
- Optional debug: env `VPHONE_VSOCK_DEBUG=1` logs control packets to stderr.

## Build and check

In an MSYS2 CLANG64 shell: `cd build && ninja qemu-system-aarch64.exe` (PATH must have
`D:/msys64/clang64/bin` and `D:/msys64/usr/bin` first). The build must pass with no new warnings
in your files. Then run `./qemu-system-aarch64.exe -device virtio-vsock-user-pci,help` and confirm
the properties are listed. You cannot boot the guest; the reviewer will test against it.

If you can, also add a small self-test that does not need a guest: not required.

## Rules

- Do not touch files outside `hw/virtio/` except the meson/Kconfig wiring (and a header under
  `include/hw/virtio/` if you want one). Do not run git commit.
- Keep QEMU coding style (4 spaces, braces, `g_autofree`, error_setg).
- Finish with: files added/changed, the device's `-device ...,help` output, and anything about the
  protocol you were unsure of.
