#!/usr/bin/env python3
"""Compare retained recordings without declaring one user's preferred version."""
from pathlib import Path
import argparse,json

NAMES={'legacy':'传灯','hearth':'万家灯火','unfinished':'长夜未尽','mute':'哑鼓','empty':'空巷','abandoned':'你放下了鼓','refused':'那人不是我','quiet':'等待天亮','alarm':'敲鼓','refuse':'拒绝','return':'拒绝后回归','full':'完整开场','skip':'跳过路径','opening':'开场短检','transition':'转场短检','pilot':'早期试录','prologue':'开场演示','drum':'鼓面片段','sea':'听海片段','oar':'听橹片段','living-scenes':'场景微动','preface-and-handover':'黑屏序幕与交接'}
NOTES={
 'director-v7-motion-20261205':'v7 · 镜头缓移版。49秒与93秒两次重构图改为6秒缓入缓出；同一幅原插画、同一最终构图。七条全流程重新录制，保留重听、选择及尾声。',
 'director-v7-camera-qa-20261205':'v7 · 镜头缓移短检。111.6秒，只到接更选项出现，用来核对运动；不是完整结局视频。',
 'director-v7-complete-20261205':'v7 · 镜头调整前。七个结局从启动全程实录，尾声说明页保留8秒；可比较原来的快速运镜。',
 'director-v7-release-20261205':'v7 · 较早完整路线。片尾说明页未保留完整，保留作版本对比。',
 'director-v7-20261205':'v7 · 早期试录，只含pilot，覆盖范围见实际视频。',
 'opening-transitions-20261205':'开场 · 图片与声景交叉淡化的专门短检。',
 'opening-v5-release-20261205':'v5 · 24秒黑屏字幕、交接与接更选项；保留完整与跳过两条路径。',
 'opening-v5-20261205':'v5 · 较早开场录制，保留完整与跳过路径。',
 'opening-v3-release-20261204':'v3 · 开幕至第一夜录制，含等待、敲鼓及拒绝路径。',
 'opening-2d-20261204':'2D开篇版本 · 等待、敲鼓、拒绝及回归路径。',
 'opening-v1-20261204':'v1开篇版本 · 等待、敲鼓及拒绝路径。'}
NOTES.update({'illustrated-v2.2':'v2.2 · 早期原插画开场演示，保留原始视频。','illustrated-v2.3':'v2.3 · 原插画场景微动与听海、听橹、鼓面片段。','black-screen-preface-v2.4':'v2.4 · feat/black-screen-preface 分支的黑屏序幕与交接演示。'})
NAMES['geng-trailer-v1']='游戏宣传片 v1'
NOTES['promo-v1-20261205']='宣传片 v1 · 约2分09秒，原插画、真实玩法与原声重新剪辑；完整游戏录像另行保留。'

def main():
 p=argparse.ArgumentParser();p.add_argument('--manifest',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
 data=json.loads(a.manifest.read_text());data['names']=NAMES;data['notes']=NOTES
 for v in data['versions']:
  for movie in v['movies']:movie['url']='https://49.0.203.127/geng-preview/'+v['version']+'/'+movie['file']
 payload=json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('<','\\u003c')
 page='''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>更 · 版本对比放映室</title><style>
 :root{color-scheme:dark}*{box-sizing:border-box}body{margin:0;background:#111615;color:#e8dfc8;font:16px/1.7 system-ui}main{max-width:1400px;margin:auto;padding:30px 24px}h1{font:34px serif}h2{font:23px serif}p{margin:10px 0}a{color:#c89b5a}select,button,input{font:inherit;color:inherit;background:#252b28;border:1px solid #685a44;padding:8px;border-radius:4px}select{width:100%;margin:5px 0}button{cursor:pointer}.pair{display:grid;grid-template-columns:1fr 1fr;gap:22px}.muted{font-size:14px;color:#b4b1a4}.note{min-height:90px}video{width:100%;background:black}details{border-top:1px solid #485047;padding:12px 0}td,th{padding:8px 12px;border-bottom:1px solid #3c443d;text-align:left}table{width:100%;border-collapse:collapse;font-size:14px}.tools{display:flex;gap:10px;flex-wrap:wrap;margin:18px 0}.tag{color:#c89b5a}textarea{width:100%;min-height:120px;color:inherit;background:#1b211e;border:1px solid #485047;padding:12px;font:inherit}.scroll{overflow:auto}code{font-size:12px;word-break:break-all}@media(max-width:800px){.pair{grid-template-columns:1fr}main{padding:20px 12px}.note{min-height:0}}
 </style><main><h1>更 · 版本对比放映室</h1><p>每个版本保留独立原片。你可以比较镜头、声音、配乐与停顿，选择更符合你感受的一版。</p><p class="muted" id="inventory"></p><p class="muted">不同版本的剧情时长可能不同。左右可分别拖动，也可指定同一时刻开始比较。为避免声音互相干扰，播放一侧时会暂停另一侧。</p><div class="pair">SIDEA SIDEB</div><div class="tools"><label>定位秒数 <input id="second" type="number" min="0" value="48" style="width:90px"></label><button id="seekBoth">两侧定位</button><button id="sea">对比转向海面（48秒）</button><button id="watch">对比回到全景（92秒）</button><button id="pause">全部暂停</button></div><details><summary>写下你的比较意见</summary><p class="muted">可记录喜欢的版本、时刻和原因。内容只用于下载成文字文件；不会自动保存或发送。</p><textarea id="feedback" placeholder="例如：我喜欢左侧第48秒开始的移动，右侧的鼓声更合适。"></textarea><button id="download">下载比较意见</button></details><details><summary>全部保留版本与原片</summary><div class="scroll"><table><thead><tr><th>版本</th><th>内容</th><th>原片</th><th>体积</th></tr></thead><tbody id="all"></tbody></table></div></details></main><script id="data" type="application/json">PAYLOAD</script><script>
 const DATA=JSON.parse(document.getElementById('data').textContent),$=id=>document.getElementById(id),esc=x=>String(x??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('"','&quot;');
 const versions=[...DATA.versions].sort((a,b)=>b.version.localeCompare(a.version));
 function load(side){const version=versions.find(v=>v.version===$(side+'Version').value),movies=version.movies;$(side+'Movie').innerHTML=movies.map(m=>'<option value="'+esc(m.file)+'">'+esc(DATA.names[m.file.replace('.mp4','')]||m.file)+'</option>').join('');if(movies.some(m=>m.file==='legacy.mp4'))$(side+'Movie').value='legacy.mp4';$(side+'Note').textContent=DATA.notes[version.version]||'历史录制；保留原片。';selectMovie(side);}
 function selectMovie(side){const version=versions.find(v=>v.version===$(side+'Version').value),m=version.movies.find(m=>m.file===$(side+'Movie').value);$(side+'Video').src=m.url;$(side+'Link').href=m.url;$(side+'Hash').textContent=m.sha256;}
 for(const side of ['a','b']){$(side+'Version').innerHTML=versions.map(v=>'<option value="'+esc(v.version)+'">'+esc(v.version)+'</option>').join('');$(side+'Version').onchange=()=>load(side);$(side+'Movie').onchange=()=>selectMovie(side);$(side+'Video').onplay=()=>$(side==='a'?'bVideo':'aVideo').pause();}
 $('aVersion').value=versions.some(v=>v.version==='director-v7-complete-20261205')?'director-v7-complete-20261205':versions[0].version;$('bVersion').value=versions.some(v=>v.version==='director-v7-motion-20261205')?'director-v7-motion-20261205':versions[0].version;load('a');load('b');
 function seek(t){for(const side of ['a','b']){const v=$(side+'Video');v.pause();if(v.readyState>=1)v.currentTime=Math.min(t,Math.max(0,v.duration-.1));else v.addEventListener('loadedmetadata',()=>v.currentTime=Math.min(t,Math.max(0,v.duration-.1)),{once:true});}}
 $('seekBoth').onclick=()=>seek(+$('second').value||0);$('sea').onclick=()=>{$('second').value=48;seek(48)};$('watch').onclick=()=>{$('second').value=92;seek(92)};$('pause').onclick=()=>{for(const s of ['a','b'])$(s+'Video').pause()};
 $('inventory').textContent='本次清单：'+versions.length+'个版本，'+versions.reduce((n,v)=>n+v.movies.length,0)+'条原片。核对时间：'+DATA.verified_at+'。逐条记录SHA256，后续版本使用新目录。';
 $('all').innerHTML=versions.flatMap(v=>v.movies.map(m=>'<tr><td>'+esc(v.version)+'</td><td>'+esc(DATA.notes[v.version]||'历史版本')+'</td><td><a href="'+esc(m.url)+'" target="_blank" rel="noopener">'+esc(DATA.names[m.file.replace('.mp4','')]||m.file)+'</a></td><td>'+(m.bytes/1048576).toFixed(1)+' MB</td></tr>')).join('');
 $('download').onclick=()=>{const text='左：'+$('aVersion').value+' / '+$('aMovie').value+'\\n右：'+$('bVersion').value+' / '+$('bMovie').value+'\\n定位：'+$('second').value+'秒\\n\\n'+$('feedback').value,a=document.createElement('a');a.href=URL.createObjectURL(new Blob([text],{type:'text/plain;charset=utf-8'}));a.download='更_版本比较意见.txt';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000)};
 </script></html>'''
 for side,key in [('SIDEA','a'),('SIDEB','b')]:
  block='<section><h2>'+('左侧' if key=='a' else '右侧')+'</h2><select id="'+key+'Version" aria-label="'+key+'版本"></select><select id="'+key+'Movie" aria-label="'+key+'影片"></select><p class="note" id="'+key+'Note"></p><video id="'+key+'Video" controls preload="metadata" playsinline></video><p><a id="'+key+'Link" target="_blank" rel="noopener">单独打开原片</a></p><details><summary>原片校验值</summary><code id="'+key+'Hash"></code></details></section>'
  page=page.replace(side,block)
 a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_text(page.replace('PAYLOAD',payload));print(json.dumps(dict(out=str(a.out),versions=len(data['versions']),movies=sum(len(v['movies']) for v in data['versions'])),ensure_ascii=False))

if __name__=='__main__':main()
