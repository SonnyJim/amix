#!/bin/sh
#
# smoke.sh -- Check the installed Certifi CA bundle on an AMIX system.
#
#     sh tests/smoke.sh
#
# Written for the 1992 Bourne shell: backticks and simple test commands only.
# Checks that the installed bundle is readable, non-empty, and has matching
# PEM certificate BEGIN and END markers.

B=/opt/amix/ssl/cert.pem
fails=0

ok()  { echo "RES ok   $*"; }
bad() { echo "RES FAIL $*"; fails=`expr $fails + 1`; }

echo "== ca-cert on-box smoke =="

if [ -s "$B" ]; then
    ok "$B exists and is non-empty"
else
    bad "$B missing or empty"
fi

if [ -r "$B" ]; then
    begins=`grep -c '^-----BEGIN CERTIFICATE-----$' "$B" 2>/dev/null`
    ends=`grep -c '^-----END CERTIFICATE-----$' "$B" 2>/dev/null`

    case "$begins" in
        ''|*[!0-9]*)
            bad "invalid PEM BEGIN count: $begins"
            begins=0
            ;;
    esac

    case "$ends" in
        ''|*[!0-9]*)
            bad "invalid PEM END count: $ends"
            ends=0
            ;;
    esac

    if [ "$begins" -gt 0 ] && [ "$begins" -eq "$ends" ]; then
        ok "$begins PEM certificate entries; BEGIN and END counts match"
    else
        bad "invalid PEM entry counts: BEGIN=$begins END=$ends"
    fi
else
    bad "$B is not readable"
fi

if [ "$fails" -eq 0 ]; then
    echo "RES smoke PASS"
else
    echo "RES smoke FAIL $fails"
fi

exit "$fails"
