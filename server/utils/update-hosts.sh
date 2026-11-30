#!/usr/bin/env bash
set -o errexit
set -o nounset
set -o pipefail

hosts_path="${BLOCK_HOSTS_PATH:?}"

# regex hostname patterns to allowlist
host_allowlist_patterns=()

# extra domains for multi-level random subdomains, since CoreDNS hosts
# wildcards only match a single label
extra_blocked_domains=(
    safeframe.googlesyndication.com
)

# this is really annoying
# surely there should be a reserved domain for this!
my_public_tld_suffix='home.elder.dev'

# we expect to have a static IP but still let's detect this each time
host_name="$(hostname)"
host_default_ip="$(ip route get 1 | sed -n 's/^.*src \([0-9.]*\) .*$/\1/p')"

# fetch HaGeZi Multi PRO domain list (without subdomains)
# https://github.com/hagezi/dns-blocklists
raw_hosts_path="${hosts_path}.raw"
curl -fsSL -o "${raw_hosts_path}" https://raw.githubusercontent.com/hagezi/dns-blocklists/main/wildcard/pro-onlydomains.txt

# emit both exact and single-label wildcard entries for CoreDNS hosts plugin
tmp_hosts_path="${hosts_path}.tmp"
{
    awk '!/^#/ && NF {print $1}' "${raw_hosts_path}"
    if [ ${#extra_blocked_domains[@]} -gt 0 ]; then
        printf '%s\n' "${extra_blocked_domains[@]}"
    fi
} | {
    if [ ${#host_allowlist_patterns[@]} -eq 0 ]; then
        cat
    else
        grep_args=(-vE)
        for pat in "${host_allowlist_patterns[@]}"; do
            grep_args+=(-e "^${pat}$")
        done
        grep "${grep_args[@]}"
    fi
} | awk '{print "0.0.0.0 " $1 " *." $1}' >"${tmp_hosts_path}"

# add entry for this server
echo "${host_default_ip} ${host_name}.${my_public_tld_suffix}." >>"${tmp_hosts_path}"

mv "${tmp_hosts_path}" "${hosts_path}"

