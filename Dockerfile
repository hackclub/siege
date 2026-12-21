# syntax=docker/dockerfile:1

FROM dhi.io/ruby:4-dev AS build

WORKDIR /rails

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test"

COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/cache "${BUNDLE_PATH}"/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

COPY . .

RUN bundle exec bootsnap precompile app/ lib/ && \
    SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile && \
    mkdir -p /usr/local/lib && cp /usr/lib/*-linux-gnu/libjemalloc.so.2 /usr/local/lib/

# hardened runtime: no shell or package manager, runs as nonroot (65532)
FROM dhi.io/ruby:4

WORKDIR /rails

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so.2"

COPY --from=build /usr/local/lib/libjemalloc.so.2 /usr/local/lib/libjemalloc.so.2
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build --chown=65532:65532 /rails /rails

USER 65532

ENTRYPOINT ["ruby", "bin/docker-entrypoint"]

EXPOSE 3000
CMD ["ruby", "bin/rails", "server", "-b", "0.0.0.0", "-p", "3000"]
