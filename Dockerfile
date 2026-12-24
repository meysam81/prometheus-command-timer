FROM busybox:1@sha256:850f8d5ddea5167d5818f023fbbf809d9dcffc9d3c844e597e26b27b401ab7d5

ARG VERSION=latest
ENV DEFAULT_VERSION=$VERSION

COPY install.sh /

ENTRYPOINT ["/install.sh"]
CMD ["--directory", "/"]
