"""Read source GLB joint motion to time the VFX study."""

import json
import struct
from pathlib import Path

import numpy as np


SOURCE = Path(__file__).resolve().parents[1] / "assets/rig/exported-model.glb"
CLIPS = {
    "Q": "Flying_Kick",
    "W": "Hurricane_Kick",
    "E": "Inside_Crescent_Kick",
    "R": "Flying_Knee_Punch_Combo",
    "D": "Punch_Combo",
    "F": "Punch_To_Elbow_Combo",
}
JOINTS = ("Arm", "Hand", "ForeArm", "Foot", "Leg")


def rotation(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([
        [1 - 2*(y*y + z*z), 2*(x*y - z*w), 2*(x*z + y*w)],
        [2*(x*y + z*w), 1 - 2*(x*x + z*z), 2*(y*z - x*w)],
        [2*(x*z - y*w), 2*(y*z + x*w), 1 - 2*(x*x + y*y)],
    ])


def source_motion():
    with SOURCE.open("rb") as file:
        file.seek(12)
        length, _ = struct.unpack("<II", file.read(8))
        model = json.loads(file.read(length))
        length, _ = struct.unpack("<II", file.read(8))
        data = file.read(length)

    def accessor(index):
        record = model["accessors"][index]
        view = model["bufferViews"][record["bufferView"]]
        columns = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[record["type"]]
        assert record["componentType"] == 5126
        return np.ndarray(
            (record["count"], columns), dtype="<f4", buffer=data,
            offset=view.get("byteOffset", 0) + record.get("byteOffset", 0),
            strides=(view.get("byteStride", 4 * columns), 4),
        )

    nodes = model["nodes"]
    parents = {child: index for index, node in enumerate(nodes) for child in node.get("children", [])}
    indices = {node.get("name"): i for i, node in enumerate(nodes)}
    joint_indices = {
        side + joint: indices["mixamorig" + side + joint]
        for side in ("Left", "Right") for joint in JOINTS
    }
    joint_indices["Hips"] = indices["mixamorigHips"]
    result = {}
    for animation in model["animations"]:
        if animation["name"] not in CLIPS.values():
            continue
        channels = {}
        for channel in animation["channels"]:
            target = channel["target"]
            sampler = animation["samplers"][channel["sampler"]]
            channels[target["node"], target["path"]] = (
                accessor(sampler["input"])[:, 0], accessor(sampler["output"]),
            )
        length = max(times[-1] for times, _ in channels.values())
        tracks = {joint: [] for joint in joint_indices}
        for t in np.arange(round(length * 30) + 1) / 30:
            poses = {}

            def sample(index, path, default):
                if (index, path) not in channels:
                    return np.array(nodes[index].get(path, default))
                times, values = channels[index, path]
                end = np.searchsorted(times, t)
                if end == 0 or end == len(times):
                    return values[0 if end == 0 else -1]
                weight = (t - times[end-1]) / (times[end] - times[end-1])
                a, b = values[end-1], values[end]
                if path == "rotation" and np.dot(a, b) < 0:
                    b = -b
                return a + (b-a) * weight

            def pose(index):
                if index not in poses:
                    basis = rotation(sample(index, "rotation", [0, 0, 0, 1]))
                    basis *= sample(index, "scale", [1, 1, 1])
                    origin = sample(index, "translation", [0, 0, 0])
                    if index in parents:
                        parent_basis, parent_origin = pose(parents[index])
                        origin = parent_basis @ origin + parent_origin
                        basis = parent_basis @ basis
                    poses[index] = basis, origin
                return poses[index]

            for joint, index in joint_indices.items():
                tracks[joint].append(pose(index)[1])
        result[animation["name"]] = {joint: np.array(points) for joint, points in tracks.items()}
    return result


if __name__ == "__main__":
    for clip, tracks in source_motion().items():
        print(clip)
        for joint, points in tracks.items():
            if joint == "Hips":
                continue
            points = points - tracks["Hips"]
            velocity = np.linalg.norm(np.diff(points, axis=0), axis=1) * 30
            peaks = [
                (round((i+1)/30, 2), round(velocity[i], 1))
                for i in range(1, len(velocity)-1)
                if velocity[i] > max(velocity[i-1], velocity[i+1], max(velocity)*0.34)
            ]
            print(joint, peaks)
