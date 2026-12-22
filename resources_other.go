//go:build !darwin && !linux

package main

func readSystem() readings { return readings{} }
