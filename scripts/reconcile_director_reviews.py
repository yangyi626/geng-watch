#!/usr/bin/env python3
"""Reconcile aggregate progress after independently recovered observations.

Never marks an incomplete route complete. Original aggregate failures and
provider responses remain retained, even after their missing seconds recover.
"""
from pathlib import Path
import argparse,datetime,json


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--root',type=Path,required=True)
    parser.add_argument('--routes',nargs='+',required=True)
    args=parser.parse_args()
    for mode in ['semantic','audio']:
        path=args.root/(mode+'-all-status.json')
        old=json.loads(path.read_text())
        states={}
        for route in args.routes:
            folder=args.root/route
            summary=json.loads((folder/'summary.json').read_text())
            review=json.loads((folder/(mode+'-review.json')).read_text())
            expected=summary['every_second_count']
            actual=sorted(row['global_second'] for row in review['seconds'])
            if not review['coverage_complete'] or review['failures'] or actual!=list(range(expected)):
                raise RuntimeError('Unresolved observation coverage: '+mode+'/'+route)
            states[route]=dict(status='inspected',seconds=expected,findings=len(review['findings']),failures=[])
        if old.get('status')=='inspected' and old.get('routes')==states:
            print(mode,'aggregate already verified');continue
        now=datetime.datetime.now(datetime.timezone.utc)
        archive=args.root/'status-history'/now.strftime('%Y%m%d-%H%M%S-%f')
        archive.mkdir(parents=True,exist_ok=True)
        (archive/path.name).write_bytes(path.read_bytes())
        new=dict(old,status='inspected',routes=states,reconciled_at=now.isoformat(),basis='Re-read complete per-route second coverage after separate recovery jobs; original aggregate retained in status-history.')
        temporary=path.with_suffix('.tmp');temporary.write_text(json.dumps(new,ensure_ascii=False,indent=2)+'\n');temporary.replace(path)
        print(mode,len(states),'routes verified against every actual second')


if __name__=='__main__':main()
