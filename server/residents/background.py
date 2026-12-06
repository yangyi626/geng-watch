"""A bounded priority lane: visible social work runs before queued diaries."""
from concurrent.futures import Future
from itertools import count
from queue import PriorityQueue, Empty
from threading import Lock, Thread


class BackgroundQueue:
    def __init__(self, maximum=32):
        self.queue = PriorityQueue(maxsize=maximum)
        self.order = count()
        self.lock = Lock()
        self.stopped = False
        self.thread = Thread(target=self._work, name="resident-background", daemon=True)
        self.thread.start()

    def submit(self, function, *args, priority=10):
        future = Future()
        with self.lock:
            if self.stopped:
                raise RuntimeError("background queue stopped")
            self.queue.put_nowait((priority, next(self.order), future, function, args))
        return future

    def _work(self):
        while True:
            try:
                _, _, future, function, args = self.queue.get(timeout=.25)
            except Empty:
                with self.lock:
                    if self.stopped and self.queue.empty():
                        return
                continue
            try:
                if future.set_running_or_notify_cancel():
                    try:
                        future.set_result(function(*args))
                    except BaseException as exc:
                        future.set_exception(exc)
            finally:
                self.queue.task_done()

    def shutdown(self, wait=True, cancel_futures=False):
        cancelled = []
        with self.lock:
            self.stopped = True
            if cancel_futures:
                while True:
                    try:
                        _, _, future, _, _ = self.queue.get_nowait()
                    except Empty:
                        break
                    cancelled.append(future)
        # No blocking sentinel insertion into a full bounded queue, and no
        # user-supplied Future callbacks run while the submission lock is held.
        for future in cancelled:
            future.cancel()
            self.queue.task_done()
        if wait:
            self.thread.join()
