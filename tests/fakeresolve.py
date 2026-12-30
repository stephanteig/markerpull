"""Minimal mock av Resolve-API-et som MarkerPull bruker.

Alle skrivende kall registreres i `WRITES` slik at testene kan bevise null
sideeffekt for scan/preview og null kall på Timeline.AddMarker.
"""

WRITES = []


class FakeMediaPoolItem(object):
    def __init__(self, uid, path, fps="25", markers=None, add_result=True):
        self.uid = uid
        self.path = path
        self.fps = fps
        self.markers = dict(markers or {})
        self.add_result = add_result  # True | False | None | Exception | callable
        self.get_markers_result = None  # overstyr GetMarkers-retur

    def GetUniqueId(self):
        return self.uid

    def GetClipProperty(self, name=None):
        return {"File Path": self.path, "FPS": self.fps}.get(name)

    def GetMarkers(self):
        if self.get_markers_result is not None:
            r = self.get_markers_result
            if isinstance(r, Exception):
                raise r
            return r
        return dict((f, dict(v)) for f, v in self.markers.items())

    def AddMarker(self, frame, color, name, note, duration, custom=""):
        WRITES.append(("mpi.AddMarker", self.uid, frame, name, custom))
        r = self.add_result
        if callable(r) and not isinstance(r, type):
            r = r(self, frame)
        if isinstance(r, Exception):
            raise r
        if r is True:
            self.markers[frame] = {"color": color, "name": name, "note": note,
                                   "duration": duration, "customData": custom}
        return r


class FakeTimelineItem(object):
    def __init__(self, uid, mpi, start=0, duration=1000, left=0, source_start=None, speed=100.0,
                 markers=None, add_result=True):
        self.uid = uid
        self.mpi = mpi
        self.start = start
        self.duration = duration
        self.left = left
        self.source_start = left if source_start is None else source_start
        self.speed = speed
        self.markers = dict(markers or {})
        self.add_result = add_result

    def GetUniqueId(self):
        return self.uid

    def GetMediaPoolItem(self):
        return self.mpi

    def GetStart(self, subframe=False):
        return self.start

    def GetDuration(self, subframe=False):
        return self.duration

    def GetLeftOffset(self, subframe=False):
        return self.left

    def GetSourceStartFrame(self):
        return self.source_start

    def GetSpeed(self):
        if isinstance(self.speed, Exception):
            raise self.speed
        return {"Percentage": self.speed, "PitchCorrection": True}

    def GetProperty(self, key=None):
        return False  # som Resolve 21.2.0.6 for "Speed" på lydklipp

    def GetMarkers(self):
        return dict((f, dict(v)) for f, v in self.markers.items())

    def AddMarker(self, frame, color, name, note, duration, custom=""):
        WRITES.append(("ti.AddMarker", self.uid, frame, name, custom))
        r = self.add_result
        if r is True:
            self.markers[frame] = {"color": color, "name": name, "customData": custom}
        return r


class FakeTimeline(object):
    def __init__(self, uid, name="Tidslinje 1", fps="25", tracks=(), start=86400):
        self.uid = uid
        self.name = name
        self.fps = fps
        self.tracks = [list(t) for t in tracks]
        self.start = start

    def GetUniqueId(self):
        return self.uid

    def GetName(self):
        return self.name

    def GetSetting(self, key=None):
        return self.fps if key == "timelineFrameRate" else None

    def GetStartFrame(self):
        return self.start

    def GetTrackCount(self, kind):
        return len(self.tracks) if kind == "audio" else 0

    def GetItemListInTrack(self, kind, index):
        return list(self.tracks[index - 1]) if kind == "audio" else []

    def AddMarker(self, *args):
        WRITES.append(("timeline.AddMarker",) + args)
        return True


class FakeProject(object):
    def __init__(self, uid, name="Testprosjekt", fps="25", timeline=None):
        self.uid = uid
        self.name = name
        self.fps = fps
        self.timeline = timeline

    def GetUniqueId(self):
        return self.uid

    def GetName(self):
        return self.name

    def GetSetting(self, key=None):
        return self.fps if key == "timelineFrameRate" else None

    def GetCurrentTimeline(self):
        return self.timeline


class FakeProjectManager(object):
    def __init__(self, project):
        self.project = project

    def GetCurrentProject(self):
        return self.project


class FakeResolve(object):
    def __init__(self, project, version="99.0.0.1"):
        self.pm = FakeProjectManager(project)
        self.version = version

    def GetProductName(self):
        return "DaVinci Resolve Studio (mock)"

    def GetVersionString(self):
        return self.version

    def GetProjectManager(self):
        return self.pm
