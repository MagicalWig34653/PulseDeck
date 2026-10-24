# Sourced by the release scripts. Uses the App Store Connect API key (path stays outside the repo).
export ASC_KEY_PATH="${ASC_KEY_PATH:-$HOME/Library/Mobile Documents/com~apple~CloudDocs/Wichtiges/AppStoreConnect Keys/Notarisierung/AuthKey_37QY6PR4A7_notarisierung.p8}"
export ASC_KEY_ID="${ASC_KEY_ID:-37QY6PR4A7}"
export ASC_ISSUER_ID="${ASC_ISSUER_ID:-1bf80cde-84f4-4ff9-87ff-e750e650e962}"
ASC_AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
