"""Render the unposed game head orthographically for landmark registration."""
import os
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

WIDTH = 768
SPAN = .370
CENTER = 1.591
cache = Path(os.environ["LOCALAPPDATA"]) / "AfterlightTools/face-fit"
cache.mkdir(parents=True, exist_ok=True)
rig = bpy.data.objects["ResidentRig"]
for bone in rig.pose.bones:
    bone.matrix_basis = Matrix.Identity(4)
for obj in bpy.data.objects:
    if obj.name.startswith(("Hair", "Studio only")):
        obj.hide_render = True
lens = bpy.data.cameras.new("Fit camera")
lens.type = "ORTHO"
lens.ortho_scale = SPAN
camera = bpy.data.objects.new("Fit camera", lens)
bpy.context.collection.objects.link(camera)
camera.location = (0., -1.80, CENTER)
camera.rotation_euler = Vector((0., 1., 0.)).to_track_quat("-Z", "Y").to_euler()
scene = bpy.context.scene
scene.camera = camera
scene.render.resolution_x = WIDTH
scene.render.resolution_y = WIDTH
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = str(cache/"head-fit-base.png")
scene.cycles.samples = 24
bpy.ops.render.render(write_still=True)
