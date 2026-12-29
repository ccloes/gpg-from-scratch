# GPG from Scratch lab container.
#   Stage 1 builds GnuPG 2.5 (post-quantum Kyber / ML-KEM) from source, because Ubuntu still packages 2.4.
#   Stage 2 is the small image students work in: gpg 2.5, git, make, python3, AWS CLI v2, user "student".
# Built by compose.yaml (service "lab"); VS Code uses it through .devcontainer/devcontainer.json.

# ---------------------------------------------------------------------------------------------
FROM ubuntu:24.04 AS gnupg-build
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates git && rm -rf /var/lib/apt/lists/*
COPY scripts/build-gnupg.sh /tmp/build-gnupg.sh
# Same tested script as `make prereqs` on Linux: pinned release tags, installs to /opt/gnupg-2.5 with an rpath.
RUN TRACE=0 PREFIX=/opt/gnupg-2.5 BIN_LINKS=/usr/local/bin bash /tmp/build-gnupg.sh

# ---------------------------------------------------------------------------------------------
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 LC_ALL=C.UTF-8

# Runtime libraries gpg 2.5 links against, plus the lab's tools. No distro gnupg: ours is in /opt.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl unzip git make python3 sudo less nano bash-completion openssh-client \
      pinentry-curses zlib1g libbz2-1.0 libsqlite3-0 libreadline8t64 \
    && rm -rf /var/lib/apt/lists/*

COPY --from=gnupg-build /opt/gnupg-2.5 /opt/gnupg-2.5
RUN for b in gpg gpgv gpgconf gpg-agent gpg-connect-agent gpgsm gpgtar dirmngr; do \
      [ -x /opt/gnupg-2.5/bin/$b ] && ln -sf /opt/gnupg-2.5/bin/$b /usr/local/bin/$b; done; \
    gpg --version | head -1 && gpg --version | grep -q Kyber

# AWS CLI v2 for the optional Quest 7 (S3 Dead Drop)
RUN arch="$(uname -m)" && tmp="$(mktemp -d)" \
    && curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${arch}.zip" -o "$tmp/awscli.zip" \
    && unzip -q "$tmp/awscli.zip" -d "$tmp" && "$tmp/aws/install" && rm -rf "$tmp" && aws --version

# Non-root lab user (uid 1000; VS Code remaps it to your own uid if they differ)
ARG USERNAME=student
RUN userdel -r ubuntu 2>/dev/null || true; \
    useradd -m -s /bin/bash -u 1000 "$USERNAME" \
    && echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USERNAME && chmod 440 /etc/sudoers.d/$USERNAME \
    # Keyring and vault live on their own volumes (compose.yaml), so keys survive container rebuilds
    && install -d -m 700 -o "$USERNAME" -g "$USERNAME" /home/$USERNAME/.gnupg /home/$USERNAME/gpg-vault \
    && echo 'export GPG_TTY=$(tty)' >> /etc/bash.bashrc \
    # verify-env.sh always runs the repo's current copy
    && ln -s /workspace/scripts/verify-env.sh /usr/local/bin/verify-env.sh

USER $USERNAME
WORKDIR /workspace
CMD ["sleep", "infinity"]
