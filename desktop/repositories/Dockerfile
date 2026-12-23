# packages.yorbrowser.com (docs/package-repositories.md): the lists of apt and dnf, signed before they come here. The packages
# themselves are on GitHub.
FROM docker.io/library/nginx:stable-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY site /srv
EXPOSE 80
