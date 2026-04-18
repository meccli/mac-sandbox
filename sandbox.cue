package sandbox

import "strings"

// Inputs from shell tags
workspace:   string        @tag(workspace)
agent_home:  string        | * "" @tag(agent_home)
network:     bool          @tag(network,type=bool)
write:       bool          @tag(write,type=bool)
extra_reads: string        | * "[]" @tag(extra_reads)

_extra_reads_list: [ for r in strings.Split(strings.Trim(extra_reads, "[]"), ",") if strings.Trim(r, " \"") != "" { strings.Trim(r, " \"") } ]

_base: """
	(version 1)
	(deny default)

	(import "system.sb")

	; Core execution
	(allow process-exec)
	(allow process-fork)
	(allow sysctl-read)
	(allow mach-lookup)
	(allow file-ioctl)

	; Essential paths for dynamic loader and system libraries
	(allow file-read*
		(subpath "/usr/lib")
		(subpath "/usr/share")
		(subpath "/System/Library")
		(subpath "/private/var/db/dyld")
		(subpath "/private/etc/ssl")
		(subpath "/private/etc/hosts")
		(subpath "/private/var/folders")
		(subpath "/Library/Preferences/Logging")
		(path "/dev/tty")
		(path "/dev/stdin")
		(path "/dev/stdout")
		(path "/dev/stderr")
		(path "/dev/null")
		(path "/dev/zero")
		(path "/dev/random")
		(path "/dev/urandom")
	)

	(allow file-write*
		(path "/dev/tty")
		(path "/dev/stdin")
		(path "/dev/stdout")
		(path "/dev/stderr")
		(path "/dev/null")
		(path "/dev/zero")
	)

	(allow file-read-metadata)
	"""

_network_rules: """
	; Network & Security Access
	(allow network-outbound)
	(allow network-inbound)
	(allow network-bind)

	(allow mach-lookup
		(global-name "com.apple.system.notification_center")
		(global-name "com.apple.networkd")
		(global-name "com.apple.nsurlsessiond")
		(global-name "com.apple.cfnetwork.AuthBrokerAgent")
		(global-name "com.apple.cfnetwork.cfnetworkagent")
		(global-name "com.apple.trustd")
		(global-name "com.apple.trustd.agent")
		(global-name "com.apple.secinitd")
		(global-name "com.apple.mDNSResponder")
		(global-name "com.apple.SystemConfiguration.configd")
		(global-name "com.apple.SystemConfiguration.DNSConfiguration")
		(global-name "com.apple.SecurityServer")
		(global-name "com.apple.quarantine")
	)
	"""

_ws_read:  "(allow file-read* (subpath \"\(workspace)\"))"
_ws_write: "(allow file-write* (subpath \"\(workspace)\"))"

// Build the list of active parts
_parts: [
	_base,
	if network { _network_rules },
	_ws_read,
	if write { _ws_write },
	if agent_home != "" { "(allow file-read* (subpath \"\(agent_home)\"))" },
	if agent_home != "" && write { "(allow file-write* (subpath \"\(agent_home)\"))" },
	for r in _extra_reads_list { "(allow file-read* (subpath \"\(r)\"))" }
]

// Join only the parts that are not null/omitted
out: strings.Join([ for p in _parts if p != _|_ { p } ], "\n")
