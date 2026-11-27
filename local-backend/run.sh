#!/bin/sh
set -e
cd "$(dirname "$0")/.."
swiftc -swift-version 5 -parse-as-library -o /tmp/idp-backend local-backend/main.swift
exec /tmp/idp-backend
