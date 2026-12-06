# Run inside lldb: command script import sampler.py ; sample <count> <interval>
import lldb, time
def sample(debugger, command, result, internal_dict):
    a = command.split(); count = int(a[0]); gap = float(a[1]); out = a[2]
    debugger.SetAsync(True)
    proc = debugger.GetSelectedTarget().GetProcess()
    lis = debugger.GetListener()
    ev = lldb.SBEvent()
    with open(out, 'w', errors='replace') as f:
        for i in range(count):
            proc.Continue()
            time.sleep(gap)
            proc.Stop()
            for _ in range(200):
                if proc.GetState() == lldb.eStateStopped: break
                lis.WaitForEvent(1, ev)
            f.write('=== sample %d\n' % i)
            for t in proc:
                f.write('thread #%d\n' % t.GetIndexID())
                for fr in list(t)[:12]:
                    mod = fr.GetModule().GetFileSpec().GetFilename() or '?'
                    f.write('  %s`%s\n' % (mod, fr.GetFunctionName() or ('0x%x' % fr.GetPC())))
    debugger.SetAsync(False)
def __lldb_init_module(debugger, internal_dict):
    debugger.HandleCommand('command script add -f sampler.sample sample')
