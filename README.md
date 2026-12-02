# MULTITOOL3000
simple mooltitool for variouse Gati 3000 programms.

## Gere Lab

First read whole document than Choose the setup for your system. Next steps will be in terminal of your choosing and Web Ui. Enjoy my nigga.

### WSL (Windows)

1. Open Command Prompt (search "cmd" in the Start menu).
2. Paste this command and press Enter:

```
curl.exe -fsSL https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main/Gere-Lab/WSL/Gere-Lab.cmd -o "%TEMP%\Gere-Lab.cmd" && "%TEMP%\Gere-Lab.cmd"
```

3. Follow the instructions in the window. You will be asked to set a root password.
4. When it finishes, open http://localhost:8080 in your browser.

Do not close the window while you use the program.

### Docker

You need Docker on a Linux machine. Run this as root (or with a user in the `docker` group):

```
bash <(curl -fsSL https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main/Gere-Lab/Docker/Gere-Lab.sh)
```

When it finishes, open http://localhost:8080 in your browser.

### LXC (Proxmox VE)

Run this as root on the Proxmox host:

```
bash <(curl -fsSL https://raw.githubusercontent.com/Gati3000/MULTITOOL3000/main/Gere-Lab/Proxmox/Gere-Lab.sh)
```

Choose "Easy setup" for the default settings, or "Manual setup" to choose the container ID, hostname, storage and network. The script creates an LXC container and installs Gere Lab in it. When it finishes, open the address shown at the end in your browser.
