#!/usr/bin/env bash
# Your own desktop: nothing to do here, because leaving the skin in use brings it back
case ${1:-} in status|apply|remove|system|system-remove) ;; *) exit 1;; esac
