# Common commands

## Panel

    cd panel && docker compose ps
    cd panel && docker compose logs -f panel
    cd panel && docker compose up -d
    cd panel && docker compose exec panel php artisan view:clear
    cd panel && docker compose exec panel php artisan migrate --seed --force

## Wings, tunnel, playit

    sudo ./wings/wings --config wings/config.yml
    ./cloudflared tunnel run mypanel
    ./playit
    curl -I https://panel.example.com/auth/login
    curl -I https://wings.example.com/api/system

## Minecraft console

    list
    save-all
    gamerule keepinventory true
    gamerule commandblocksenabled false
    gamerule playerssleepingpercentage 0

## Checks

    df -h
    free -h
    docker ps
    docker stats --no-stream
