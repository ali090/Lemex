#!/usr/bin/env python3
"""Joins sources/src/<id>.cfg.js with sources/src/core.js into sources/<id>.js."""
import glob
import os

root = os.path.join(os.path.dirname(__file__), '..', 'sources')
core = open(os.path.join(root, 'src', 'core.js'), encoding='utf-8').read()
for cfg in sorted(glob.glob(os.path.join(root, 'src', '*.cfg.js'))):
    name = os.path.basename(cfg)[:-len('.cfg.js')]
    out = open(cfg, encoding='utf-8').read().rstrip() + '\n\n' + core
    with open(os.path.join(root, name + '.js'), 'w', encoding='utf-8') as f:
        f.write(out)
    print('built', name + '.js')
