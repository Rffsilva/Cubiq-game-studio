"""The empty kingdom: flat ground at y = 0 on which castle, lands and modes build."""
def build(m):
    if 'kingdom' not in [w['name'] for w in m.call('world_list')['worlds']]:
        m.call('world_create', dict(name='kingdom', generator='flat', params=dict(height=0, top='grass', under='dirt'), make_default=True))
    m.call('world_open', name='kingdom'); m.call('lighting_set', dict(time=15.5, ambient=.45, fog_m=400))
