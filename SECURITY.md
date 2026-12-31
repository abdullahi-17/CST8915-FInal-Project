# RetailOps security reporting

Report a suspected vulnerability privately through GitHub's **Report a vulnerability** option if available. Otherwise use a private contact channel listed on the maintainer's [profile](https://github.com/abdullahi-17). If neither is available, open a public issue asking for a private channel without describing the issue.

Include the affected repository, commit, expected behaviour and observed impact. Use test data. Remove credentials, order details, tokens and connection strings from logs and screenshots.

Only test systems you control. If a credential was exposed, revoke or rotate it before cleaning up the files and history. Keep local settings, Terraform state, plans and kubeconfig outside Git.
