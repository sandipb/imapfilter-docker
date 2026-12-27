FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979

ARG IMAPFILTER_CONFIG=/config
ARG IMAPFILTER_LOGS=/logs

ENV HOME=${IMAPFILTER_CONFIG}
WORKDIR ${IMAPFILTER_CONFIG}

RUN groupadd --gid 2000 app \
	&& useradd --uid 2000 --gid app --no-create-home --home-dir "${IMAPFILTER_CONFIG}" app \
	&& install -d -o app -g app "${IMAPFILTER_CONFIG}" "${IMAPFILTER_LOGS}"

VOLUME ${IMAPFILTER_CONFIG}
VOLUME ${IMAPFILTER_LOGS}

RUN apt-get update \
	&& DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
		ca-certificates imapfilter moreutils \
	&& rm -rf /var/lib/apt/lists/*

USER app

COPY ./entrypoint.sh /

ENTRYPOINT ["/entrypoint.sh"]
