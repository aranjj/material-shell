pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/aran"
    readonly property string cachePath: homeDir + "/.cache/hyprquickshell/ical_cache.json"
    readonly property int pollIntervalMs: 15 * 60 * 1000

    property var events: [] // [{ summary, location, startMs, endMs, allDay, dateKey, timeLabel }]
    property bool loading: false
    property int subscriberCount: 0

    readonly property var sources: ConfigService.widgetCalendarSources || []
    readonly property bool hasSources: Array.isArray(sources) && sources.length > 0

    readonly property var nextEvent: {
        const list = upcomingEvents(1);
        return list.length > 0 ? list[0] : null;
    }

    onSourcesChanged: {
        if (hasSources) refresh();
        else events = [];
    }

    function acquire() {
        subscriberCount += 1;
        if (subscriberCount === 1 && hasSources) refresh();
    }

    function release() {
        if (subscriberCount > 0) subscriberCount -= 1;
    }

    function eventsOnDate(dateKey) {
        const out = [];
        for (let i = 0; i < (events || []).length; i++) {
            if (events[i] && events[i].dateKey === dateKey) out.push(events[i]);
        }
        return out;
    }

    function upcomingEvents(limit) {
        const now = Date.now() - 5 * 60 * 1000;
        const cap = limit > 0 ? limit : 10;
        const out = [];
        for (let i = 0; i < (events || []).length && out.length < cap; i++) {
            const ev = events[i];
            if (!ev) continue;
            if ((ev.endMs || ev.startMs || 0) >= now || ev.allDay && ev.dateKey >= Qt.formatDate(new Date(), "yyyy-MM-dd")) {
                out.push(ev);
            }
        }
        return out;
    }

    function refresh() {
        if (!hasSources || parseProc.running) return;
        loading = true;
        parseProc.command = [
            "python3", "-c",
            [
                "import sys,os,json,time,glob,urllib.request,datetime",
                "cache_path=sys.argv[1]",
                "sources=json.loads(sys.argv[2])",
                "now=time.time()",
                "os.makedirs(os.path.dirname(cache_path),exist_ok=True)",
                "cache={}",
                "try:",
                "  if os.path.exists(cache_path): cache=json.load(open(cache_path,'r',encoding='utf-8'))",
                "except Exception: cache={}",
                "def read_src(src):",
                "  s=os.path.expanduser(str(src).strip())",
                "  if s.startswith('http://') or s.startswith('https://'):",
                "    ent=cache.get(s)",
                "    if ent and (now - ent.get('ts',0)) < 900:",
                "      return [ent.get('body','')]",
                "    try:",
                "      req=urllib.request.Request(s,headers={'User-Agent':'HyprQuickShell/1.0'})",
                "      body=urllib.request.urlopen(req,timeout=6).read().decode('utf-8','replace')",
                "      cache[s]={'ts':now,'body':body}",
                "      return [body]",
                "    except Exception:",
                "      return [ent.get('body','')] if ent else []",
                "  if os.path.isdir(s):",
                "    return [open(p,'r',encoding='utf-8',errors='replace').read() for p in sorted(glob.glob(os.path.join(s,'*.ics')))]",
                "  if os.path.isfile(s):",
                "    return [open(s,'r',encoding='utf-8',errors='replace').read()]",
                "  return []",
                "def parse_dt(val):",
                "  v=val.strip()",
                "  if len(v)==8 and v.isdigit():",
                "    d=datetime.datetime.strptime(v,'%Y%m%d')",
                "    return int(d.timestamp()*1000),True,d.strftime('%Y-%m-%d'),'All day'",
                "  utc=v.endswith('Z')",
                "  core=v.rstrip('Z')[:15]",
                "  if 'T' in core:",
                "    fmt='%Y%m%dT%H%M%S' if len(core)==15 else '%Y%m%dT%H%M'",
                "    dt=datetime.datetime.strptime(core,fmt)",
                "    if utc:",
                "      dt=dt.replace(tzinfo=datetime.timezone.utc).astimezone()",
                "    return int(dt.timestamp()*1000),False,dt.strftime('%Y-%m-%d'),dt.strftime('%H:%M')",
                "  return 0,False,'',''",
                "out=[]",
                "for src in sources:",
                "  for raw in read_src(src):",
                "    unfolded=raw.replace('\\r\\n ','').replace('\\n ','').replace('\\r\\n\\t','').replace('\\n\\t','')",
                "    in_ev=False; cur={}",
                "    for line in unfolded.splitlines():",
                "      if line=='BEGIN:VEVENT': in_ev=True; cur={}; continue",
                "      if line=='END:VEVENT':",
                "        if in_ev and 'DTSTART' in cur and 'SUMMARY' in cur:",
                "          try:",
                "            ms,all_day,dkey,tlbl=parse_dt(cur['DTSTART'])",
                "            end_ms=ms",
                "            if 'DTEND' in cur:",
                "              ems,_,_,_=parse_dt(cur['DTEND'])",
                "              if ems>0: end_ms=ems",
                "            if ms>0:",
                "              out.append({'summary':cur['SUMMARY'].replace('\\\\,',',').replace('\\\\n',' '),'location':cur.get('LOCATION','').replace('\\\\,',','),'startMs':ms,'endMs':end_ms,'allDay':all_day,'dateKey':dkey,'timeLabel':tlbl})",
                "          except Exception: pass",
                "        in_ev=False; cur={}; continue",
                "      if in_ev and ':' in line:",
                "        k,v=line.split(':',1)",
                "        k=k.split(';',1)[0].upper()",
                "        cur[k]=v",
                "try:",
                "  tmp=cache_path+'.tmp'",
                "  open(tmp,'w',encoding='utf-8').write(json.dumps(cache))",
                "  os.replace(tmp,cache_path)",
                "except Exception: pass",
                "out.sort(key=lambda x:x['startMs'])",
                "print(json.dumps(out[:250]))"
            ].join("\n"),
            root.cachePath,
            JSON.stringify(root.sources || [])
        ];
        parseProc.running = true;
    }

    Process {
        id: parseProc
        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                if (!root.hasSources) {
                    root.events = [];
                    return;
                }
                try {
                    const parsed = JSON.parse(text.trim() || "[]");
                    if (Array.isArray(parsed)) {
                        root.events = parsed;
                        console.log("QS_DEBUG [Calendar]", "events=" + parsed.length);
                    }
                } catch (e) {
                    console.warn("[CalendarService] Parse error:", e);
                }
            }
        }
        onExited: (code, status) => {
            root.loading = false;
        }
    }

    Timer {
        interval: root.pollIntervalMs
        repeat: true
        running: root.subscriberCount > 0 && root.hasSources
        onTriggered: root.refresh()
    }
}
