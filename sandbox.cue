package sandbox

import "strings"

// Inputs from shell tags
workspace: string @tag(workspace)
network:   bool   @tag(network,type=bool)
write:     bool   @tag(write,type=bool)

_base: """
	(version 1)
	(deny default)

	(import "system.sb")

	; Core execution
	(allow process-exec)
	(allow process-fork)
	(allow sysctl-read)
	(allow mach-lookup)

	; Essential paths for dynamic loader and system libraries
	(allow file-read*
		(subpath "/usr/lib")
		(subpath "/usr/share")
		(subpath "/System/Library")
		(subpath "/private/var/db/dyld")
		(subpath "/private/etc/ssl")
		(subpath "/private/etc/hosts")
		(subpath "/Library/Preferences/Logging")
	)

	(allow file-read-metadata)
	"""

_network_rules: """
	; Network Access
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
]

// Join only the parts that are not null/omitted
out: strings.Join([ for p in _parts if p != _|_ { p } ], "\n")
