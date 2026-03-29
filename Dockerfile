# Build Stage for Go-based Security Tools
FROM golang:1.22-bullseye AS go-builder
ENV GO111MODULE=on

# Install all necessary ProjectDiscovery and Go-based VAPT tools
RUN go install -v github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest && \
    go install -v github.com/projectdiscovery/httpx/cmd/httpx@latest && \
    go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest && \
    go install -v github.com/projectdiscovery/dnsx/cmd/dnsx@latest && \
    go install -v github.com/projectdiscovery/katana/cmd/katana@latest && \
    go install -v github.com/projectdiscovery/naabu/v2/cmd/naabu@latest && \
    go install -v github.com/projectdiscovery/cdncheck/cmd/cdncheck@latest && \
    go install -v github.com/projectdiscovery/interactsh/cmd/interactsh-client@latest && \
    go install -v github.com/ffuf/ffuf/v2@latest && \
    go install -v github.com/owasp-amass/amass/v4/...@master && \
    go install -v github.com/lc/gau/v2/cmd/gau@latest && \
    go install -v github.com/hahwul/dalfox/v2@latest && \
    go install -v github.com/LukaSikic/subzy@latest && \
    go install -v github.com/tomnomnom/waybackurls@latest && \
    go install -v github.com/tomnomnom/anew@latest && \
    go install -v github.com/tomnomnom/qsreplace@latest && \
    go install -v github.com/tomnomnom/assetfinder@latest && \
    go install -v github.com/tomnomnom/gf@latest

# Final Stage
FROM ubuntu:22.04

# Prevent interactive prompts during apt installs
ENV DEBIAN_FRONTEND=noninteractive
ENV PATH="/usr/local/bin:/opt/obsidian/tools:/root/go/bin:${PATH}"

# Install core runtime dependencies (Python, OS Networking Tools)
RUN apt-get update && apt-get install -y \
    python3 \
    python3-pip \
    python3-venv \
    nmap \
    sqlmap \
    whatweb \
    curl \
    git \
    wget \
    jq \
    bind9-dnsutils \
    unzip \
    && rm -rf /var/lib/apt/lists/*

# Copy Go tools from builder
COPY --from=go-builder /go/bin/* /usr/local/bin/

WORKDIR /opt/obsidian

# Install Python dependencies first (layer caching)
COPY requirements.txt .
RUN pip3 install --no-cache-dir -r requirements.txt && \
    pip3 install --no-cache-dir arjun

# Scaffold external custom scripts and repos (LinkFinder, SecretFinder, XSStrike)
RUN mkdir -p tools/LinkFinder tools/SecretFinder tools/XSStrike && \
    curl -sL https://raw.githubusercontent.com/pimps/CVE-2018-7600/master/drupa7-CVE-2018-7600.py -o tools/drupalgeddon2.py && chmod +x tools/drupalgeddon2.py && \
    git clone https://github.com/GerbenJavado/LinkFinder.git tools/LinkFinder && pip3 install --no-cache-dir -r tools/LinkFinder/requirements.txt && \
    git clone https://github.com/m4ll0k/SecretFinder.git tools/SecretFinder && pip3 install --no-cache-dir -r tools/SecretFinder/requirements.txt && \
    git clone https://github.com/s0md3v/XSStrike.git tools/XSStrike && pip3 install --no-cache-dir -r tools/XSStrike/requirements.txt

# Initialize standard nuclei templates and GF patterns
RUN nuclei -update-templates && \
    mkdir -p /root/.gf && \
    git clone https://github.com/1ndianl33t/Gf-Patterns.git /tmp/gf-patterns && \
    cp /tmp/gf-patterns/*.json /root/.gf/ && \
    rm -rf /tmp/gf-patterns

# Copy the remaining project codebase
COPY . .

# Set execute permissions on runner scripts
RUN chmod +x recon.sh scanner.sh run.sh

# Entrypoint default runs hunt.py
ENTRYPOINT ["python3", "hunt.py"]
CMD ["-h"]
