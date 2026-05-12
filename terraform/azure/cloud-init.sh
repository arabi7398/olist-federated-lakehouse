#!/bin/bash
# Install Docker and Docker Compose
apt-get update
apt-get install -y ca-certificates curl gnupg git
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch="$(dpkg --print-architecture)" signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  "$(. /etc/os-release && echo "$VERSION_CODENAME")" stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Add azureuser to docker group
usermod -aG docker azureuser

# Auto-shutdown script to prevent draining the $100 budget
# This cron job runs at 2:00 AM every day and shuts down the VM.
echo "0 2 * * * root /sbin/shutdown -h now" > /etc/cron.d/auto-shutdown

# Clone the repository (as azureuser)
sudo -u azureuser bash -c 'cd ~ && git clone https://github.com/YOUR_ORG/DPro.git && cd DPro && cp .env.example .env'
