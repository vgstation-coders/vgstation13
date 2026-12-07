#!/bin/sh

#Project dependencies file
#Used by the Github Actions CI workflow, the tools/bootstrap scripts
#and the TGS scripts.

# byond version
export BYOND_MAJOR=516
export BYOND_MINOR=1689

#node version
export NODE_VERSION=16
export NODE_VERSION_PRECISE=22.10.0

# SpacemanDMM git tag
export SPACEMAN_DMM_VERSION=suite-1.11

# Python version for the CI scripts
export PYTHON_VERSION=3.14

#rust_g git tag
export RUST_G_VERSION=7.1.0

# auxtools release, for the static check of known BYOND bugs (https://github.com/auxtools/auxtools)
export AUXTOOLS_VERSION=4.0.0
