#!/usr/bin/env python3
import sys
import os
from PIL import Image

"""
Find duplicate icon states in DMI files, and DMI files whose image holds fewer icons than their states' frames and dirs
need (BYOND then reads the later states' frames from the wrong cells, or from nothing).
"""

__author__ = "Damian"
__version__ = "0.1.0"
__license__ = "WTFPL"


def file_contains_duplicate_icon_states(filename: str):
    try:
        image = Image.open(filename)
    except:
        print(f"{filename}: An error occurred opening this file.")
        return True # whatever, you get the point, something's wrong
    desc = image.info.get("Description")
    if desc is None:
        print(f"{filename}: No Description metadata (invalid DMI?)")
        return False
    states = set()
    output = False
    for line in desc.splitlines():
        if not line.startswith("state = \""):
            continue
        state_name = line[9:-1]
        if state_name in states:
            print(f"{filename}: duplicate icon state: {state_name}")
            output = True
        else:
            states.add(state_name)
    if file_is_missing_frames(filename, image, desc):
        output = True
    return output

# Every frame of every dir of every state is one cell of the image, in order, so the image needs at least that many cells.
def file_is_missing_frames(filename: str, image, desc: str):
    width = height = 32
    needed = 0
    dirs = frames = 1
    in_state = False
    for line in desc.splitlines():
        key, _, value = line.strip().partition(" = ")
        if not value:
            continue
        if line.startswith("state = "):
            if in_state:
                needed += dirs * frames
            in_state = True
            dirs = frames = 1
        elif key == "width" and not in_state:
            width = int(value)
        elif key == "height" and not in_state:
            height = int(value)
        elif key == "dirs":
            dirs = int(value)
        elif key == "frames":
            frames = int(value)
    if in_state:
        needed += dirs * frames
    cells = (image.width // width) * (image.height // height)
    if cells < needed:
        print(f"{filename}: the image holds {cells} icons of {width}x{height}, but its states need {needed}")
        return True
    return False

def main():
    if(len(sys.argv) != 2):
        print("You must pass a file or directory as the first argument.")
        sys.exit(1)

    path = sys.argv[1]
    if os.path.isfile(path):
        sys.exit(file_contains_duplicate_icon_states(path))

    elif os.path.isdir(path):
        exit_code = 0
        for root, dirs, files in os.walk(path):
            for file in files:
                if not file.endswith(".dmi"):
                    continue
                if file_contains_duplicate_icon_states(os.path.join(root, file)):
                    exit_code += 1
        sys.exit(exit_code)
    else:
        print("Argument was not a file nor a directory. What are you doing?")
        sys.exit(-1)

if __name__ == "__main__":
    main()
