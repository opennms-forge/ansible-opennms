#!/usr/bin/python
# Copyright 2026 Ronny Trommer <ronny@no42.org>
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stands in for a service manager in checks: reports a change, does nothing.

Select it with
`module_defaults: {ansible.builtin.service: {use: fake_service}}`.
"""

from ansible.module_utils.basic import AnsibleModule


def main():
    module = AnsibleModule(
        argument_spec={"name": {"type": "str"}, "state": {"type": "str"}},
        supports_check_mode=True,
    )
    module.exit_json(changed=True)


if __name__ == "__main__":
    main()
