import re,collections,sys
txt=open(sys.argv[1],errors='replace').read()
idle=re.compile(r'NtWait|SleepCondition|WaitOnAddress|NtDelayExecution|NtRemoveIoCompletion|ZwWait|DbgBreak|NtYield|NtSignalAndWait|NtUserMsgWait|NtUserGetMessage|NtGdi|NtDeviceIoControlFile|NtWaitForAlert')
lockw=re.compile(r'bql_lock|qemu_mutex_lock|getenv|EnterCriticalSection|AcquireSRWLock|start_exclusive|run_on_cpu|tlb_flush_on_src|qemu_cond_wait|async_safe')
leaf=collections.Counter(); incl=collections.Counter(); blocked=collections.Counter(); kinds=collections.Counter()
ns=txt.count('=== sample')
for blk in re.split(r'\nthread #\d+\n', '\n'+txt)[1:]:
    fr=[l.strip() for l in blk.split('\n') if l.startswith('  ')]
    if not fr: continue
    names=[f.split('`',1)[1] for f in fr]; mods=[f.split('`',1)[0] for f in fr]
    isv=any('mttcg_cpu_thread_fn' in x or 'cpu_exec' in x for x in names) or mods[0]=='?'
    if idle.search(names[0]) or (len(names)>1 and idle.search(names[1]) and 'ntdll' in mods[0].lower()):
        w=[x for x in names if lockw.search(x)]
        if w:
            chain=' < '.join([x for x in names if not re.search(r'^(Nt|Rtl|Zw|Sleep|Wait)',x)][:3])
            blocked[chain[:150]]+=1
        continue
    k=names[0] if mods[0].lower().startswith('qemu') else ('[jit code]' if mods[0]=='?' else mods[0]+'!'+names[0])
    leaf[k[:100]]+=1
    for x in set(names): incl[x[:100]]+=1
    kinds['vcpu' if isv else 'other']+=1
tot=sum(leaf.values())
print('samples',ns,'| running thread-samples',tot,'= %.2f threads busy on average'%(tot/ns), dict(kinds))
print('blocked-on-lock thread-samples',sum(blocked.values()),'= %.2f threads waiting on average'%(sum(blocked.values())/ns))
print('--- where running threads are (leaf)')
for k,v in leaf.most_common(30): print('%5.1f%%  %s'%(100*v/tot,k))
print('--- inclusive')
for k,v in incl.most_common(25): print('%5.1f%%  %s'%(100*v/tot,k))
print('--- lock waits')
for k,v in blocked.most_common(12): print('%4d  %s'%(v,k))
