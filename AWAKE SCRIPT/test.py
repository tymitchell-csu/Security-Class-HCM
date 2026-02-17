import matplotlib.pyplot as plt
fig, ax = plt.subplots(figsize=(8,6))
# Draw platform rectangle
ax.set_xlim(0, 10)
ax.set_ylim(0, 10)
ax.axis('off')
# Platform layer
platform_rect = plt.Rectangle((1,1), 8, 2, fc='#D3D3D3', ec='black')
ax.add_patch(platform_rect)
ax.text(5, 2, 'Infor OS Platform\n(common services: security, workflow, integration)', fontsize=9, ha='center', va='center')
# FSM and HCM boxes on top of platform
fsm_rect = plt.Rectangle((1.5, 4), 3, 2, fc='#ADD8E6', ec='black')
hcm_rect = plt.Rectangle((5.5, 4), 3, 2, fc='#ADD8E6', ec='black')
ax.add_patch(fsm_rect)
ax.add_patch(hcm_rect)
ax.text(3, 5, 'FSM\n(Financials & Supply Mgmt)', fontsize=9, ha='center')
ax.text(7, 5, 'HCM\n(HR Talent Management)', fontsize=9, ha='center')
# Portal and user
portal_rect = plt.Rectangle((3.5, 7.2), 3, 1, fc='#90EE90', ec='black')
ax.add_patch(portal_rect)
ax.text(5, 7.7, 'Infor OS Portal (Ming.le)\nUser Interface', fontsize=8, ha='center')
# Arrows from portal to modules
ax.arrow(5, 7.2, -1.5, -1.2, length_includes_head=True, head_width=0.2, head_length=0.3, fc='black')
ax.arrow(5, 7.2, 1.5, -1.2, length_includes_head=True, head_width=0.2, head_length=0.3, fc='black')
# External system box and arrow to platform (via ION)
ext_rect = plt.Rectangle((0.2, 4), 1.0, 1.0, fc='#FFD700', ec='black')
ax.add_patch(ext_rect)
ax.text(0.7, 4.5, 'External\nSystems', fontsize=8, ha='center')
# ION label near platform
ax.text(1, 3, 'ION', fontsize=9, ha='left', fontweight='bold')
ax.arrow(1.2, 4, 0, -1, length_includes_head=True, head_width=0.2, head_length=0.3, fc='black')
# external arrow to ION
ax.arrow(1.2, 4.5, 0, -0.5, length_includes_head=True, head_width=0.1, head_length=0.2, fc='black')
# Async/IPA label inside platform
ax.text(8.5, 2.5, 'IPA (Workflows)\nAsync Processing', fontsize=7, ha='center')
plt.tight_layout()
plt.savefig('infor_arch.png')