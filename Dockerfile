FROM ghcr.io/astral-sh/uv:0.13.15@sha256:9e1afff0fa28872489c48436636abdb8b81f1a7cb4ad2052e73cb28b834f0027 AS uv_source

FROM node:26-bookworm-slim@sha256:bc0a2afd3b74ce12222fc8bab99271e66257f021078f5f4a5d687a77d280c1d9 AS node_source

FROM duckdb/duckdb:2.0.1@sha256:bea79f93bb3af272364f74739bf14348d12cc7f998e743258c9bbbd0915b2f95 AS duckdb_source

FROM ghcr.io/osgeo/gdal:ubuntu-full-3.13.4@sha256:6bd883215351afb34f7169ff6b322f87459f751e38740c7060164f1cbcb4db93

ARG GIT_VERSION
ENV GIT_VERSION=${GIT_VERSION}

ARG GIT_HASH=unknown
ENV GIT_HASH=${GIT_HASH}

ARG KART_VERSION=0.17.1

ENV KART_ALLOW_FROM_GIT=1

COPY --from=uv_source /uv /uvx /bin/
COPY --from=duckdb_source /duckdb /bin/

RUN apt-get update && apt-get install -y jq software-properties-common wget

# Get the latest GIT
RUN add-apt-repository ppa:git-core/ppa -y && apt update && apt install git -y

# Install Node.js
COPY --from=node_source /usr/local/bin/node /usr/local/bin/node
COPY --from=node_source /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
    && ln -s /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx

# Install Kart from local CI bundle if present, otherwise download release
COPY version.txt dist* /tmp/dist/
RUN if ls /tmp/dist/Kart-*.tar.gz 1> /dev/null 2>&1; then \
      echo "Installing Kart from dist bundle..." && \
      tar -xz -C /opt --strip-components=1 -f /tmp/dist/Kart-*.tar.gz; \
    else \
      echo "dist bundle not found, downloading Kart release v${KART_VERSION}..." && \
      wget https://github.com/koordinates/kart/releases/download/v${KART_VERSION}/Kart-${KART_VERSION}-linux-x86_64.tar.gz && \
      tar xvf Kart-${KART_VERSION}-linux-x86_64.tar.gz && \
      mv Kart-${KART_VERSION}-linux-x86_64/kart /opt/kart && \
      rm -fr Kart-${KART_VERSION}-linux-x86_64/ Kart-${KART_VERSION}-linux-x86_64.tar.gz; \
    fi && \
    rm -rf /tmp/dist

ENV PATH="/opt/kart:${PATH}"

RUN kart --version
RUN gdal --version
RUN jq --version
RUN git --version
RUN uv --version
RUN node --version
RUN duckdb --version