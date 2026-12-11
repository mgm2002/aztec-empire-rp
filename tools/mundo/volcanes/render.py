import trimesh, numpy as np, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
fig = plt.figure(figsize=(14,5)); ax = fig.add_subplot(111, projection="3d")
offs = {"Popocatepetl": (0,0), "Iztaccihuatl": (1300, -3200)}
for nm,(ox,oz) in offs.items():
    sc = trimesh.load(f"out/{nm}.glb")
    for gname, g in sc.geometry.items():
        v = g.vertices/0.28; f = g.faces
        if hasattr(g.visual, "to_color"):
            col = g.visual.to_color().face_colors[:, :3]/255 if hasattr(g.visual.to_color(), "face_colors") else None
        else: col=None
        try: col = g.visual.to_color().vertex_colors[f].mean(1)[:, :3]/255
        except Exception: col = np.array([[0.8,0.8,0.8]]*len(f))
        tri = np.stack([v[f][:,:,0]+ox, v[f][:,:,2]+oz, v[f][:,:,1]], -1)
        pc = Poly3DCollection(tri[::1], facecolors=col, linewidths=0); ax.add_collection3d(pc)
ax.set_xlim(-2500,4000); ax.set_ylim(-6000,2500); ax.set_zlim(0,2200); ax.set_box_aspect((6500,8500,2200*1.0))
ax.view_init(elev=4, azim=-150); ax.axis("off")
plt.savefig("out/preview.png", dpi=110, bbox_inches="tight", facecolor=(0.75,0.8,0.85))
