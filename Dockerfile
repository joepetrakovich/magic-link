FROM node:20-trixie AS base

FROM base AS deps

# hashicorp/tap/terraform
# azure-cli
# azure-functions-core-tools@4
# aws-cli/2.30.3

# Make the version configurable
# https://github.com/hashicorp/terraform/releases
ARG TERRAFORM_VERSION=1.13.3

# Install packages available through apt
RUN apt-get update && apt-get install -y \
  bash-completion \
  curl \
  git \
  unzip \
  groff \
  less \
  jq \
  mandoc \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# Install Terraform as root user
RUN curl -fsSL https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_amd64.zip -o /tmp/terraform.zip \
  && unzip /tmp/terraform.zip -d /tmp \
  && mv /tmp/terraform /usr/local/bin/ \
  && rm -rf /tmp/* \
  && terraform version

## Install azure cli
RUN curl -fsSL https://aka.ms/InstallAzureCLIDeb | bash

## Install Azure CLI extensions
RUN az extension add --name communication --yes

## Install azure functions core tools
RUN npm i -g azure-functions-core-tools@4
RUN npm i -g http-server

## Install awscli
RUN curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o /tmp/awscliv2.zip \
  && unzip /tmp/awscliv2.zip -d /tmp \
  && /tmp/aws/install \
  && rm -rf /tmp/awscliv2.zip /tmp/aws \
  && aws --version

FROM deps AS app

# Copy project folders and files
COPY aws/ /app/aws/
COPY azure/ /app/azure/
COPY output/ /app/output/
COPY templates/ /app/templates/
COPY magiclink-cli.sh /app/magiclink-cli.sh

# Fix ownership before switching to node user
RUN chown -R node:node /app

# Make the CLI script executable
RUN chmod +x /app/magiclink-cli.sh

# Set working directory
WORKDIR /app

# Switch to non-root user
USER node

# Set the entry point to the magiclink-cli script
ENTRYPOINT ["/app/magiclink-cli.sh"]