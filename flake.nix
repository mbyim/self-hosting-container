{
  description = "Self-hosting container - nginx reverse proxy for LibreTranslate and similar services";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};

          entrypoint = pkgs.writeShellScript "entrypoint" ''
            set -euo pipefail

            export PORT="''${PORT:-8080}"
            export LIBRETRANSLATE_HOST="''${LIBRETRANSLATE_HOST:-libretranslate}"
            export LIBRETRANSLATE_PORT="''${LIBRETRANSLATE_PORT:-5000}"

            ${pkgs.gettext}/bin/envsubst \
              '$PORT $LIBRETRANSLATE_HOST $LIBRETRANSLATE_PORT' \
              < /etc/nginx/nginx.conf.template > /tmp/nginx.conf

            mkdir -p /tmp/client_body /tmp/proxy /tmp/fastcgi /tmp/uwsgi /tmp/scgi

            echo "==> nginx proxy on port $PORT"
            echo "    LibreTranslate -> ''${LIBRETRANSLATE_HOST}:''${LIBRETRANSLATE_PORT}"

            exec ${pkgs.nginx}/bin/nginx -c /tmp/nginx.conf -g 'daemon off;'
          '';

        in {
          dockerImage = pkgs.dockerTools.buildLayeredImage {
            name = "self-hosted-proxy";
            tag = "latest";
            contents = with pkgs; [
              bashInteractive
              coreutils
              gettext
              nginx
              cacert
            ];
            extraCommands = ''
              mkdir -p etc/nginx app/public tmp
              cp ${pkgs.nginx}/conf/mime.types etc/nginx/mime.types
              cp ${self}/nginx/nginx.conf.template etc/nginx/nginx.conf.template
              cp ${self}/public/index.html app/public/index.html
            '';
            config = {
              Cmd = [ "${entrypoint}" ];
              ExposedPorts."8080/tcp" = {};
              Env = [
                "PORT=8080"
                "LIBRETRANSLATE_HOST=libretranslate"
                "LIBRETRANSLATE_PORT=5000"
                "SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
              ];
              WorkingDir = "/app";
            };
          };

          default = entrypoint;
        }
      );

      devShells = forAllSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system}; in {
          default = pkgs.mkShell {
            packages = with pkgs; [
              nginx
              docker
              docker-compose
              gettext
            ];
          };
        }
      );
    };
}
