"""Idempotent neighbor conversations: separate local brains, shared audible words."""
import copy
import json
from pathlib import Path

SOCIAL = json.loads((Path(__file__).resolve().parents[2] / 'data/residents/social_scenes.json').read_text())['pairs']


class SocialWorld:
    def prepare_social(self, run_id):
        if not self.social_enabled:
            return
        jobs = []
        with self.store.lock:
            w = self.store.load(run_id)
            n = max(w['completed_reports'], default=0) if w else 0
            if not n:
                return
            self.social_futures={k:f for k,f in self.social_futures.items() if not f.done() or (k[0]==run_id and k[1]==w['epoch'] and k[2].startswith(f'social:{n}:'))}
            scenes = w.setdefault('social_scenes', {})
            for pair in SOCIAL:
                a, b = pair['speakers']
                if not all(w['people'][id]['alive'] for id in [a,b]):
                    continue
                identity = f'social:{n}:{pair["street"]}'
                key=(run_id,w["epoch"],identity)
                if identity in scenes and (scenes[identity]["status"]=="ready" or key in self.social_futures):
                    continue
                locals_ = [self.local(w, id) for id in [a,b]]
                # Shared scene claims are no stronger than both participants know.
                grief = all(any(e.get('original_kind',e['kind'])=='loss_known' for e in x['local_evidence']) for x in locals_)
                alarm = all(any(e['kind']=='drum_heard' and e['night']==n for e in x['local_evidence']) for x in locals_)
                kind = 'grief' if grief else ('alarm' if alarm else 'quiet')
                scene = {'id':identity,'night':n,'street':pair['street'],'speakers':[a,b],
                         'status':'pending','mode':'pending','lines':[], 'epoch':w['epoch'],
                         'cause':kind,'source':'同处一地的交谈'}
                scenes[identity]=scene
                jobs.append((copy.deepcopy(scene),copy.deepcopy(pair),locals_))
            self.store.save(w)
        for scene,pair,locals_ in jobs:
            key=(run_id,scene["epoch"],scene["id"])
            with self.store.lock:
                if key not in self.social_futures:
                    self.social_futures[key]=self.fast_pool.submit(self._generate_social,run_id,scene,pair,locals_)

    def _generate_social(self,run_id,scene,pair,locals_):
        from .service import text, parse_model
        lines=[]
        live = bool(self.gateway.key)
        try:
            if not live:
                raise ValueError('authored mode')
            for i,id in enumerate(scene['speakers']):
                local=copy.deepcopy(locals_[i])
                # The listener receives only the first spoken sentence, not its private prompt.
                local['neighbor_exchange']={'event_id':scene['id'],'partner_id':scene['speakers'][1-i],
                     'heard_words':lines[0]['speech'] if lines else ''}
                messages=self._messages(local)
                messages[0]['content']+='\n你正和身边熟人低声说两句，不是在回答更夫。只用自己的局部证据或对方刚说的话；不泄露隐藏秘密，不预知未来。action必须none。话短且有来回，不讲工艺格言。'
                raw,_=self.gateway.complete(messages,timeout=getattr(self.gateway,'social_timeout',10.0))
                obj=parse_model(raw)
                lines.append({'resident_id':id,'speech':text(obj.get('speech'),40),
                              'demeanor':obj.get('demeanor','working_calm')})
        except Exception:
            live=False
            lines=[{'resident_id':id,'speech':line,'demeanor':locals_[i]['demeanor_last']}
                   for i,(id,line) in enumerate(zip(scene['speakers'],pair['lines'][scene['cause']]))]
        with self.store.lock:
            w=self.store.load(run_id)
            if (not w or w['epoch']!=scene['epoch'] or max(w['completed_reports'],default=0)!=scene['night']
                    or not all(w['people'][id]['alive'] for id in scene['speakers'])):
                return
            saved=w.get('social_scenes',{}).get(scene['id'])
            if not saved or saved['status']!='pending':return
            saved.update(status='ready',mode='live' if live else 'authored',lines=lines)
            # Store an attributed utterance, never silently promote it to a world fact.
            for i,id in enumerate(scene['speakers']):
                other=lines[1-i]
                w['people'][id]['memory'].append(f'第{scene["night"]}晨，与{other["resident_id"]}同处交谈；对方说：“{other["speech"]}”')
            event={'id':scene['id'],'night':scene['night'],'kind':'neighbor_exchange','subject':scene['speakers'][0],
                   'street':scene['street'],'summary':'；'.join(x['resident_id']+'说：'+x['speech'] for x in lines),
                   'source':scene['speakers'][0], 'known':{id:{'via':scene['speakers'][0],'night':scene['night'],'hop':0} for id in scene['speakers']}}
            if not any(e['id']==event['id'] for e in w['events']):w['events'].append(event)
            self.store.save(w)

    def diary(self,run_id,id):
        with self.store.lock:
            w=self.store.load(run_id)
            if not w or id not in w['people'] or not w['people'][id]['alive']:
                raise ValueError('unknown living resident')
        self._queue_diary_after_social(run_id,id)
        with self.store.lock:return self.public(self.store.load(run_id))

    def social_public(self,w):
        n=max(w['completed_reports'],default=0)
        # Current morning only; no future scenes or private prompt projection.
        return [{k:copy.deepcopy(s[k]) for k in ['id','night','street','speakers','status','mode','lines','cause','source']}
                for s in w.get('social_scenes',{}).values() if s['night']==n and s['status']=='ready'
                and all(w['people'][id]['alive'] for id in s['speakers'])]

    def provenance_public(self,w):
        visible=[]
        for e in w['events']:
            if e['kind'] not in ['neighbor_exchange','gift_received','rescue_seen','loss_known','no_drum']:continue
            visible.append({k:copy.deepcopy(e.get(k)) for k in ['id','night','kind','summary','street','source','subject','known']})
        return visible[-60:]

    def _queue_diary_after_social(self,run_id,id):
        # The visible scene lane gets first turn; diary admission cannot seize
        # the player's single background slot while those scenes are pending.
        self.fast_pool.submit(self._schedule_diary,run_id,id)

    def knowledge_public(self,w):
        result={}
        for id,p in w['people'].items():
            local=self.local(w,id) if p['alive'] else (p.get('last_alive_snapshot') or {})
            result[id]=copy.deepcopy(local.get('local_evidence',[]))
        return result
