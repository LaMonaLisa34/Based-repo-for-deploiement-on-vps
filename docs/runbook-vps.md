# Runbook — Configuration et sécurisation du VPS

**Projet :** Pixelforge – Maison Lefèvre  
**Auteur :** Mona van Willigen  
**Date :** 16 décembre 2026  
**Phase 1 :** Prise en main et sécurisation du VPS

## 1. Environnement technique

| Paramètre | Valeur |
|---|---|
| Machine virtuelle | vm-09 |
| Système | Ubuntu 24.04.5 LTS |
| Virtualisation | KVM / QEMU |
| Architecture | x86-64 |
| Adresse IP publique | 141.95.126.70 |
| Adresse IP interne | 10.10.10.109 |
| Utilisateur | ubuntu |
| Port SSH externe | 2209 |
| Port SSH interne | 22 |
| Port HTTP externe | 8109 |

L'infrastructure physique est mutualisée. Les interventions sont limitées à la machine virtuelle attribuée. Les redirections de ports sont gérées par l'hôte Proxmox.

## 2. Connexion initiale

Depuis le poste local :

```bash
ssh -p 2209 ubuntu@141.95.126.70
```

Identification du système :

```bash
hostnamectl
```

## 3. Mise à jour du système

```bash
sudo apt update && sudo apt upgrade -y
sudo reboot
```

Après reconnexion, vérification du noyau :

```bash
uname -r
```

**Résultats :**

- 18 paquets mis à jour, dont 5 mises à jour de sécurité.
- Passage du noyau 6.8.0-147-generic au noyau 6.8.0-155-generic.
- Aucune mise à jour restante constatée après reconnexion.

## 4. Modification du mot de passe

```bash
passwd
```

Le mot de passe initial a été remplacé par un mot de passe personnel robuste. Aucun identifiant secret n'est conservé dans la documentation.

## 5. Authentification par clé SSH

Génération d'une paire de clés ED25519 depuis le poste local :

```bash
ssh-keygen -t ed25519 -C "simplon-vm09" -f ~/.ssh/id_ed25519_simplon
```

La clé privée est protégée par une passphrase et conservée sur le poste local.

Copie de la clé publique :

```bash
ssh-copy-id -i ~/.ssh/id_ed25519_simplon.pub -p 2209 ubuntu@141.95.126.70
```

Vérification :

```bash
ssh -i ~/.ssh/id_ed25519_simplon -p 2209 ubuntu@141.95.126.70
```

**Résultat :** connexion par clé réussie.

## 6. Configuration d'un alias SSH

Fichier local : `~/.ssh/config`

```ssh-config
Host simplon-vm09
    HostName 141.95.126.70
    User ubuntu
    Port 2209
    IdentityFile ~/.ssh/id_ed25519_simplon
    IdentitiesOnly yes
```

Commande de connexion simplifiée :

```bash
ssh simplon-vm09
```

## 7. Durcissement de SSH

Modification du fichier `/etc/ssh/sshd_config` :

```text
PasswordAuthentication no
```

Vérification et redémarrage du service :

```bash
sudo sshd -T | grep -i passwordauthentication
sudo sshd -t && sudo systemctl restart ssh
```

Une session SSH doit rester ouverte pendant cette opération afin de permettre une correction en cas d'erreur.

Test de connexion par clé :

```bash
ssh simplon-vm09
```

Test de connexion sans clé :

```bash
ssh -o PubkeyAuthentication=no simplon-vm09
```

Résultat obtenu :

```text
Permission denied (publickey).
```

L'authentification par mot de passe est refusée. Le port SSH interne reste inchangé afin de préserver la redirection configurée sur l'hôte.

## 8. Protection avec Fail2ban

Installation :

```bash
sudo apt install fail2ban -y
```

Configuration du fichier `/etc/fail2ban/jail.local` :

```ini
[sshd]
enabled = true
maxretry = 5
findtime = 10m
bantime = 1h
```

Redémarrage et vérification :

```bash
sudo systemctl restart fail2ban
sudo fail2ban-client status sshd
```

Contrôle des paramètres effectifs :

```bash
sudo fail2ban-client get sshd maxretry
sudo fail2ban-client get sshd findtime
sudo fail2ban-client get sshd bantime
sudo systemctl is-enabled fail2ban
```

| Paramètre | Résultat |
|---|---|
| Tentatives maximales | 5 |
| Fenêtre de surveillance | 600 secondes |
| Durée du bannissement | 3600 secondes |
| Démarrage automatique | enabled |
| Jail sshd | Active |

Vérification de la provenance des connexions :

```bash
sudo journalctl -u ssh -n 20 --no-pager
```

Les journaux affichent l'adresse IP publique du client observé. La redirection réseau conserve donc l'adresse source pour les connexions vérifiées.

## 9. Maintenance et dépannage

Consulter les journaux SSH :

```bash
sudo journalctl -u ssh -n 50 --no-pager
```

Consulter l'état de Fail2ban :

```bash
sudo fail2ban-client status sshd
```

Débannir une adresse IP légitime, si nécessaire, depuis une session autorisée :

```bash
sudo fail2ban-client set sshd unbanip ADRESSE_IP
```

## 10. Validation

| Critère | Statut |
|---|---|
| Connexion SSH distante | Validé |
| Mise à jour du système | Validé |
| Modification du mot de passe | Validé |
| Authentification par clé SSH | Validé |
| Refus de l'authentification par mot de passe | Validé |
| Configuration de Fail2ban | Validé |
| Conservation des ports imposés | Validé |

La machine virtuelle est prête pour la phase de déploiement de l'application.

La configuration de Fail2ban a été vérifiée. Aucun bannissement réel n'a été provoqué volontairement.