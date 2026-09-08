# Dispatch scope boundaries

Dispatch separates workstation preparation from requested third-party
application deployment. This boundary prevents a successful installer tool from
quietly becoming a replacement endpoint-management platform.

## 1. Post-reimage workstation preparation

Drivers, Windows patching, prerequisite validation and domain join belong to
post-reimage preparation. Dispatch may measure these prerequisites, but the
application deployment flow does not own or silently perform them.

## 2. Requested third-party applications

The following products are application-deployment candidates once their
installer type, silent arguments, staging authorization and detection rule are
confirmed:

- Cisco Secure Client
- Entrust Certificate Identity / Certificate Agent
- AutoCAD
- Python
- Anaconda
- OpenStudio
- EnergyPlus
- DesignBuilder
- Mendeley

Cisco is the only product in this list with two completed real pilot cycles.
Entrust remains blocked for real use pending observed detection metadata. The
remaining named products are candidates, not approved catalogue entries.

## 3. Explicitly out of scope

- NRC security or management scripts;
- security-agent configuration or remediation;
- Altiris, MECM or Intune package pushes and policy enforcement;
- domain join and enterprise device-management enrollment as application side
  effects.

Dispatch must not duplicate, bypass, overwrite or claim ownership of Altiris,
MECM, Intune, or the NRC security script. It may report a prerequisite or handoff
condition and stop. A new integration with any of those systems requires a
separate architecture decision and authorization.
