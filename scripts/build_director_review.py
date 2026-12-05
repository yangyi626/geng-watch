#!/usr/bin/env python3
"""Build a navigable per-second video/image/audio review from retained evidence."""
from pathlib import Path
import argparse
import html
import json

NAMES={'legacy':'传灯','hearth':'万家灯火','unfinished':'长夜未尽','mute':'哑鼓','empty':'空巷','abandoned':'你放下了鼓','refused':'那人不是我'}


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--review',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    parser.add_argument('--base',required=True)
    parser.add_argument('--commit',required=True)
    parser.add_argument('--evidence',type=Path)
    parser.add_argument('--perception',type=Path,help='Directory of route.json summaries measured from local full movies')
    parser.add_argument('--routes',nargs='+',default=list(NAMES))
    args=parser.parse_args()
    routes={}
    for route,name in NAMES.items():
        if route not in args.routes:continue
        folder=args.review/route
        summary=json.loads((folder/'summary.json').read_text())
        measured=json.loads((folder/'seconds.json').read_text())
        visual=json.loads((folder/'semantic-review.json').read_text())
        auditory=json.loads((folder/'audio-review.json').read_text())
        alignment=json.loads((folder/'alignment.json').read_text())
        meta=json.loads((args.review.parent/(route+'.json')).read_text())
        assert visual['coverage_complete'] and auditory['coverage_complete']
        assert not meta['fast_logic_test'] and meta['ending']==route and meta['passed']
        byv={x['global_second']:x for x in visual['seconds']}
        bya={x['global_second']:x for x in auditory['seconds']}
        perception_path=args.perception/(route+'.json') if args.perception else None
        perception=json.loads(perception_path.read_text()) if perception_path and perception_path.exists() else {}
        bym={x['second']:x for x in perception.get('seconds',[])}
        music_path=args.perception/(route+'-music.json') if args.perception else None
        music=json.loads(music_path.read_text()) if music_path and music_path.exists() else {}
        disposition_file=folder/'author-review.json'
        disposition=json.loads(disposition_file.read_text()) if disposition_file.exists() else dict(status='pending',items=[])
        rows=[]
        for row in measured:
            t=row['second'];v=byv.get(t,{});a=bya.get(t,{})
            rows.append(dict(t=t,step=row['step'],night=row['night'],frame=row['image'],visual=v.get('visual',''),audio=a.get('audio',''),rms=row['rms_db'],peak=row['peak_db'],speech=row['speech'],text=' / '.join(x['text'] for x in row['text']),sources=', '.join(x['id'] for x in row['audio_sources']),choices=row['choices'],issues=list(dict.fromkeys(row['issues']+v.get('issues',[])+a.get('issues',[])))))
            rows[-1]['perception']=bym.get(t)
            # The original player tag was not updated when its stream changed.
            # Use an independently correlated music source in the reader view,
            # while keeping the original telemetry JSON untouched for audit.
            matched=[e for e in music.get('events',[]) if e['start_seconds']<=t]
            names=[]
            for source in row['audio_sources']:
                if source.get('bus')=='Music':
                    names.append(matched[-1]['matched'] if matched else '音乐轨（源名未核对）')
                else:names.append(source['id'])
            rows[-1]['sources']=', '.join(names)
            rows[-1]['dispositions']=[item.get('disposition','') for item in disposition.get('items',[]) if item.get('second',-1)<=t<=item.get('through_second',item.get('second',-1)) and item.get('disposition')]
        routes[route]=dict(name=name,summary=summary,alignment=alignment,review=disposition,rows=rows,actions=meta['actions'],state=dict(trust=meta['state'].get('trust',70),alive=sum(p['alive'] for p in meta['state'].get('residents',[])) if meta['state'] else 20,seed=meta['seed']),coverage=dict(pictures=len(rows),visual=len(visual['seconds']),audio=len(auditory['seconds'])))
        routes[route]['perception']={k:v for k,v in perception.items() if k!='seconds'}
        routes[route]['music']=music
    evidence=json.loads(args.evidence.read_text()) if args.evidence else {}
    payload=json.dumps(dict(base=args.base.rstrip('/')+'/',commit=args.commit,routes=routes,evidence=evidence),ensure_ascii=False,separators=(',',':')).replace('<',chr(92)+'u003c')
    page='''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>更 v7 · 七结局完整录像与逐秒检视</title><style>
:root{color-scheme:dark;--paper:#e8dfc8;--gold:#c89b5a;--muted:#aaa396}*{box-sizing:border-box}body{margin:0;background:#111414;color:var(--paper);font:16px/1.65 system-ui,sans-serif}main{max-width:1320px;margin:auto;padding:32px 24px 80px}h1{font:36px/1.4 serif;margin:0 0 12px}h2{font:24px/1.5 serif;margin:24px 0 10px}p{margin:8px 0}a{color:var(--gold)}button,select,input{font:inherit;color:inherit;background:#242727;border:1px solid #4a453b;border-radius:5px;padding:7px 12px}button{cursor:pointer}button:hover{border-color:var(--gold)}nav{display:flex;gap:8px;flex-wrap:wrap;margin:24px 0}nav button[aria-current=true]{color:var(--gold);border-color:var(--gold)}video{width:100%;max-height:68vh;background:#000;display:block}.muted{color:var(--muted);font-size:14px}.stats{display:flex;gap:24px;flex-wrap:wrap;padding:16px 0}.stats strong{color:var(--gold)}.toolbar{display:flex;align-items:center;gap:12px;flex-wrap:wrap;margin:16px 0}table{border-collapse:collapse;width:100%;font-size:14px}td,th{border-bottom:1px solid #343632;text-align:left;vertical-align:top;padding:10px}th{color:var(--muted);font-weight:500}td img{width:160px;max-width:26vw;display:block;cursor:pointer}.when{white-space:nowrap;color:var(--gold)}.pill{font-size:12px;color:var(--gold)}details{border-top:1px solid #343632;padding:12px 0}summary{cursor:pointer;color:var(--gold)}.actions{display:flex;gap:8px;flex-wrap:wrap}.actions button{font-size:13px}.warning{color:#e9b57a}code{font-size:13px;word-break:break-all}.scroll{overflow:auto}#sheets img{width:100%;margin-bottom:12px}#review{white-space:pre-wrap}@media(max-width:700px){main{padding:20px 12px}.optional{display:none}td,th{padding:6px}td img{width:105px}h1{font-size:27px}.stats{gap:12px}video{max-height:50vh}}
</style><main><h1>更 · 七个结局，七条完整守望</h1><p>每条录像从启动页开始，保留字幕、交接、重听、沿途选择、每个清晨与结局尾声。视频为服务器实际运行游戏的连续实录。</p><p class="muted">逐秒检视包含最终成片提图、实际混音测量、声画观察、独立纯音频复核和问题处理记录。文字识别与声音识别有不确定之处，已结合字幕、原音及时间轴核对。每秒的图片和音频记录均可查阅并跳转播放。</p><p id="source" class="muted"></p><nav id="nav"></nav><h2 id="name"></h2><video id="movie" controls preload="metadata" playsinline></video><div class="stats" id="stats"></div><p id="link"></p><div class="actions" id="actions"></div><details><summary>本路线检视结果与修复记录</summary><div id="review"></div></details><details><summary>真实帧率、连续时间戳与声画同步证据</summary><div id="timing"></div></details><details id="sheetDetails"><summary>查看本路线每秒缩略图总览</summary><div id="sheets"></div></details><h2>逐秒画面与声音</h2><div class="toolbar"><button id="prev">前45秒</button><span id="range"></span><button id="next">后45秒</button><label>跳到第 <input id="second" type="number" min="0" value="0" style="width:95px"> 秒</label><button id="jump">查看</button><label><input id="onlyIssues" type="checkbox"> 只看复核条目</label></div><div class="scroll"><table><thead><tr><th>时刻</th><th>实际画面</th><th>画面记录</th><th>实际声音记录</th><th class="optional">音量／源／字幕</th></tr></thead><tbody id="rows"></tbody></table></div><p class="muted">点击时刻或缩略图，会从完整视频对应秒数播放。音量值来自每秒解码PCM；峰值与RMS代表不同测量。安静、黑屏和等待本身不列为故障。</p></main><script id="data" type="application/json">PAYLOAD</script><script>
const DATA=JSON.parse(document.getElementById('data').textContent),$=id=>document.getElementById(id),keys=Object.keys(DATA.routes);let current=keys[0],start=0;const esc=s=>String(s??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;'),tm=t=>Math.floor(t/60).toString().padStart(2,'0')+':'+Math.floor(t%60).toString().padStart(2,'0');
$('source').innerHTML='分支 <a href="https://github.com/yangyi626/geng-watch/tree/feat/director-v7">feat/director-v7</a> · 交付提交 <code>'+esc(DATA.commit)+'</code>';
function seek(t){$('movie').currentTime=t;$('movie').play().catch(()=>{})}
function renderRows(){const r=DATA.routes[current],issues=$('onlyIssues').checked,rows=issues?r.rows.filter(x=>x.issues.length):r.rows.slice(start,start+45);$('range').textContent=issues?'全部复核条目':tm(start)+'—'+tm(Math.min(start+44,r.rows.length-1));$('second').value=start;$('rows').innerHTML=rows.map(x=>'<tr><td><button class="when" data-t="'+x.t+'">'+tm(x.t)+'</button><p class="pill">'+esc(x.night?'第'+x.night+'夜':'开场')+'</p></td><td><img loading="lazy" src="'+DATA.base+'qa/'+current+'/'+x.frame+'" data-t="'+x.t+'" alt="第'+x.t+'秒"></td><td>'+esc(x.visual)+(x.issues.length?'<p class="warning">'+x.issues.map(esc).join('<br>')+'</p>':'')+'</td><td>'+esc(x.audio)+'</td><td class="optional"><p>峰值 '+x.peak+' dBFS<br>RMS '+x.rms+' dBFS</p><p class="muted">'+esc(x.sources)+'</p><p>'+esc(x.text)+'</p></td></tr>').join('');$('rows').querySelectorAll('[data-t]').forEach(e=>e.onclick=()=>seek(+e.dataset.t));}
function pick(id){current=id;start=0;const r=DATA.routes[id],s=r.summary;$('name').textContent=r.name;$('movie').src=DATA.base+id+'.mp4';$('stats').innerHTML='<span>完整时长 <strong>'+tm(s.duration)+'</strong></span><span>逐秒画面 <strong>'+r.coverage.pictures+'</strong></span><span>声音复核 <strong>'+r.coverage.audio+'秒</strong></span><span>信任 <strong>'+r.state.trust+'</strong></span><span>存活 <strong>'+r.state.alive+'/20</strong></span>';$('link').innerHTML='<a href="'+DATA.base+id+'.mp4" target="_blank" rel="noopener">单独打开完整视频</a> · <a href="'+DATA.base+'qa/'+id+'/seconds.json" target="_blank" rel="noopener">逐秒原始测量</a> · <a href="'+DATA.base+'qa/'+id+'/semantic-review.json" target="_blank" rel="noopener">声画观察</a> · <a href="'+DATA.base+'qa/'+id+'/audio-review.json" target="_blank" rel="noopener">纯音频复核</a>';$('actions').innerHTML=r.actions.map(a=>'<button data-t="'+a.at+'">'+tm(a.at)+' '+esc(a.action)+'</button>').join('');$('actions').querySelectorAll('button').forEach(b=>b.onclick=()=>seek(+b.dataset.t));$('review').textContent=r.review.summary||JSON.stringify(r.review,null,2);$('timing').innerHTML='<p>成片 '+s.frames+' 帧 / '+s.fps+' fps；实际录制速度 '+s.capture_measured_fps.toFixed(2)+' 帧/秒。相邻画面时间戳最大间隔误差 '+(s.max_pts_step_error*1000).toFixed(5)+' 毫秒。</p><p>语音原素材与最终混音相关检验：最低相关系数 '+r.alignment.minimum_correlation.toFixed(3)+'，各段偏差范围 '+r.alignment.offset_spread_ms.toFixed(3)+' 毫秒。</p><p>视频SHA256：<code>'+s.sha256+'</code></p>';$('sheets').innerHTML='';$('sheetDetails').open=false;document.querySelectorAll('nav button').forEach(b=>b.setAttribute('aria-current',b.dataset.id===id));renderRows();}
$('nav').innerHTML=keys.map(id=>'<button data-id="'+id+'">'+esc(DATA.routes[id].name)+'</button>').join('');document.querySelectorAll('nav button').forEach(b=>b.onclick=()=>pick(b.dataset.id));$('prev').onclick=()=>{start=Math.max(0,start-45);renderRows()};$('next').onclick=()=>{start=Math.min(Math.floor((DATA.routes[current].rows.length-1)/45)*45,start+45);renderRows()};$('jump').onclick=()=>{start=Math.max(0,Math.min(DATA.routes[current].rows.length-1,+$('second').value||0));renderRows()};$('onlyIssues').onchange=renderRows;$('sheetDetails').ontoggle=()=>{if($('sheetDetails').open&&!$('sheets').children.length){$('sheets').innerHTML=DATA.routes[current].summary.contact_sheets.map(s=>'<img loading="lazy" src="'+DATA.base+'qa/'+current+'/'+s+'" alt="逐秒缩略图">').join('')}};pick(current);
</script></html>'''
    page=page.replace('<nav id="nav"></nav>','<details><summary>检视方法与已修复问题</summary><div id="method"></div></details><nav id="nav"></nav>')
    page=page.replace("pick(current);", "$('method').textContent=DATA.evidence.summary||'每秒提图与音频测量、逐秒声画和独立纯音频识别，结合原音、字幕、关键画面和转场复核。模型的每个观察只是证据线索；发现的确定问题在游戏或录制器修复后重新完整录制。';pick(current);")
    page=page.replace('<h2>逐秒画面与声音</h2>','<details><summary>镜头运动与声音连续性测量</summary><div id="perception"></div></details><h2>逐秒画面与声音</h2>')
    page=page.replace('<nav id="nav"></nav>','<details><summary>急移修正前后：连续实录对比</summary><div id="comparison"></div></details><nav id="nav"></nav>')
    page=page.replace("+' dBFS</p><p class=\"muted\">'", "+' dBFS</p>'+motionCell(x.perception)+'<p class=\"muted\">'")
    page=page.replace("$('sheets').innerHTML='';", "showPerception(r);$('sheets').innerHTML='';")
    page=page.replace("+'</p>':'')+'</td><td>'+esc(x.audio)", "+'</p>':'')+(x.dispositions.length?'<p class=\"muted\">复核：'+x.dispositions.map(esc).join('<br>')+'</p>':'')+'</td><td>'+esc(x.audio)")
    helpers='''
function motionCell(p){if(!p)return '';return '<p class="muted">'+(p.camera_peak_px_s===null?'画面运动：本秒未取得可靠跟踪':('镜头峰值 '+p.camera_peak_px_s.toFixed(1)+' px/s · '+p.camera_peak_width_pct_s.toFixed(2)+'%画宽/s'))+'<br>100ms音量最大变化 '+p.largest_100ms_change_db.toFixed(1)+' dB</p>';}
function showPerception(r){const p=r.perception;if(!p?.method){$('perception').textContent='这条记录未附加画面光流测量。';return;}let text='<p>'+esc(p.interpretation)+'</p>';if(p.quiet_scene.samples)text+='<p>夜间静景：95%的有效样本，画面移动速度不超过 '+p.quiet_scene.speed_p95.toFixed(2)+' px/s。此值包含插画微动及估计误差。</p>';if(p.opening.samples)text+='<p>开场交接：图像中心移动峰值 '+p.opening.speed_max.toFixed(1)+' px/s。推进、平移与转场需要结合实录判断。</p>';text+='<p>以每秒6次的画面跟踪检查移动与急移，以每100毫秒的PCM音量检查声音连续性。黑屏及淡化期间不强行估计镜头速度。逐秒数据列在下方；数值只是复核线索。</p>';if(r.music?.events?.length){text+='<p>配乐源名通过最终混音与四首原曲的声纹相关比对确认；原播放器标签在换曲后不会更新，原始记录保持原样。本表显示复核后的曲名，匹配只说明播的是哪一首。</p><ul>'+r.music.events.map(e=>'<li>'+tm(e.start_seconds)+' · '+esc(e.matched)+' · 相关系数 '+e.correlation.toFixed(3)+'</li>').join('')+'</ul>';}$('perception').innerHTML=text;}
function showComparison(){const c=DATA.evidence.camera_comparison;if(!c){$('comparison').textContent='本报告未附加对比片。';return;}let body='<p>'+esc(c.summary)+'</p><div class="actions">';for(const [key,label] of [['sea','灯下转海面'],['watch','鼓前转全景']])body+='<button data-shot="'+key+'">对比：'+label+'</button>';body+='</div><div style="display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px"><div><p>修正前</p><video id="beforeVideo" controls preload="none" src="'+esc(c.before_url)+'"></video></div><div><p>修正后</p><video id="afterVideo" controls preload="none" src="'+esc(c.after_url)+'"></video></div></div><p class="muted">对比默认静音，以便专注运动；可分别打开声音核对。图中红线为修正前，金线为修正后。单位：1280×720实片像素/秒。</p><div id="motionChart"></div>';$('comparison').innerHTML=body;const show=key=>{const shot=c.shots[key],lo=shot.start,hi=shot.end,max=800,w=720,h=140,points=rows=>rows.map(r=>((r.time-lo)/(hi-lo)*w).toFixed(2)+','+(h-Math.min(max,r.speed_px_per_second)/max*h).toFixed(2)).join(' ');$('motionChart').innerHTML='<svg viewBox="-35 -16 780 190" role="img" aria-label="'+esc(key)+'镜头速度对比"><path d="M0 0V140H720" fill="none" stroke="#777"/><text x="-34" y="8" fill="#aaa" font-size="12">800</text><text x="-18" y="140" fill="#aaa" font-size="12">0</text><text x="0" y="162" fill="#aaa" font-size="12">'+lo.toFixed(1)+'s</text><text x="675" y="162" fill="#aaa" font-size="12">'+hi.toFixed(1)+'s</text><polyline points="'+points(shot.before)+'" fill="none" stroke="#df8270" stroke-width="2"/><polyline points="'+points(shot.after)+'" fill="none" stroke="#c89b5a" stroke-width="2"/></svg>';for(const id of ['beforeVideo','afterVideo']){const v=$(id);v.muted=true;v.currentTime=lo;v.play().catch(()=>{});v.ontimeupdate=()=>{if(v.currentTime>hi)v.pause()};}};$('comparison').querySelectorAll('[data-shot]').forEach(b=>b.onclick=()=>show(b.dataset.shot));}
'''
    page=page.replace('const DATA=',helpers+'\nconst DATA=')
    page=page.replace('</script></html>','showComparison();</script></html>')
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(page.replace('PAYLOAD',payload))
    print(json.dumps(dict(out=str(args.out),bytes=args.out.stat().st_size,routes={k:len(v['rows']) for k,v in routes.items()}),ensure_ascii=False))


if __name__=='__main__':main()
