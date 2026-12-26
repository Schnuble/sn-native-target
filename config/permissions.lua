-- Optional server-only ACE. Enable before using this tool on a shared server.
Config = Config or {}
Config.Permissions = {
    Raycast = {
        enabled = false,
        permission = 'raycast.use',
        label = 'Raycast inspector',
        description = 'Inspect targets and edit local objects with /raycast.'
    }
}

exports('GetGamePermissions', function() return Config.Permissions end)
