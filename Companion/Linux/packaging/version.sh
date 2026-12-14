#!/bin/sh
sed -n 's/^__version__ = "\(.*\)"/\1/p' "$(dirname "$0")/../offhand_companion/__init__.py"
