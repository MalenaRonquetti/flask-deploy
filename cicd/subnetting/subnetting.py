"""
Subnetting script (opdracht CI/CD-presentatie, slide 26)
Netwerk 192.168.0.0/24. INPUT: aantal hosts (2..250).
OUTPUT: subnetmasker, prefix, totaal adressen, bruikbare adressen,
netwerkadres, eerste host, laatste host, broadcast, tabel van alle subnetten.
Uitvoeren: python3 subnetting.py 50      (of zonder argument: vraagt de input)
"""
import sys

BASE = "192.168.0"           # netwerken 192.168.0.x


def prefix_for_hosts(hosts):
    """Kleinste prefix (/24../30) met genoeg bruikbare adressen voor 'hosts'."""
    if not isinstance(hosts, int) or not 2 <= hosts <= 250:
        raise ValueError("aantal hosts moet tussen 2 en 250 liggen")
    for prefix in range(30, 23, -1):          # /30 = 2 hosts ... /24 = 254 hosts
        if 2 ** (32 - prefix) - 2 >= hosts:
            return prefix
    raise ValueError("past niet in een /24")


def subnet_mask(prefix):
    """/26 -> '255.255.255.192'"""
    bits = (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF
    return ".".join(str((bits >> s) & 0xFF) for s in (24, 16, 8, 0))


def total_addresses(prefix):
    return 2 ** (32 - prefix)


def usable_addresses(prefix):
    return total_addresses(prefix) - 2


def subnets(prefix):
    """Lijst van alle subnetten in 192.168.0.0/24 als dicts."""
    size = total_addresses(prefix)
    result = []
    for start in range(0, 256, size):
        result.append({
            "network": f"{BASE}.{start}",
            "first": f"{BASE}.{start + 1}",
            "last": f"{BASE}.{start + size - 2}",
            "broadcast": f"{BASE}.{start + size - 1}",
        })
    return result


def report(hosts):
    p = prefix_for_hosts(hosts)
    first = subnets(p)[0]
    lines = [
        f"Gevraagd aantal hosts : {hosts}",
        f"1. Subnetmasker       : {subnet_mask(p)}",
        f"2. Prefix             : /{p}",
        f"3. Totaal adressen    : {total_addresses(p)}",
        f"4. Bruikbare adressen : {usable_addresses(p)}",
        f"5. Netwerkadres       : {first['network']}",
        f"6. Eerste host        : {first['first']}",
        f"7. Laatste host       : {first['last']}",
        f"8. Broadcastadres     : {first['broadcast']}",
        f"9. Alle subnetten ({len(subnets(p))}):",
        f"   {'Nr':>3}  {'Netwerk':<15} {'Eerste host':<15} {'Laatste host':<15} {'Broadcast':<15}",
    ]
    for i, s in enumerate(subnets(p), 1):
        lines.append(f"   {i:>3}  {s['network']:<15} {s['first']:<15} {s['last']:<15} {s['broadcast']:<15}")
    return "\n".join(lines)


if __name__ == "__main__":
    value = sys.argv[1] if len(sys.argv) > 1 else input("Aantal hosts (2-250): ")
    try:
        print(report(int(value)))
    except ValueError as e:
        print(f"Fout: {e}")
        sys.exit(1)
