#!/bin/bash
# Put /tmp/shots on a branch of its own.
rm -rf /tmp/b; mkdir /tmp/b; cd /tmp/b; git init -q -b "$1"; cp /tmp/shots/* . ; git add -A
git -c user.name=captures -c user.email=captures@users.noreply.github.com commit -qm "$1"
AUTH=$(git -C "$GITHUB_WORKSPACE" config --get http.https://github.com/.extraheader)
git -c http.extraheader="$AUTH" push -f "https://github.com/$GITHUB_REPOSITORY.git" "$1"
