component {
    this.name = "MedManage";
    this.logoPath = "/assets/medical_management_logo.png";
    
    this.datasource = "medical_management_app";
    
    this.serialization.preserveCaseForStructKey = true;

    // CommandBox installs jwt-cfml outside the src webroot.
    // Resolve from Application.cfc so a request under /api does not
    // point this mapping at src/modules instead.
    this.mappings["/jwtcfml"] = getCanonicalPath(getDirectoryFromPath(getCurrentTemplatePath()) & "../modules/jwtcfml");

    public boolean function onApplicationStart() {
        application.softwareName = this.name;
        application.datasourceName = this.datasource;
        application.logoPath = this.logoPath;
        application.hostName = this.name;
        application.environmentSlug = server.system.environment.APP_ENV_SLUG;
        application.jwtSecretKey = server.system.environment.JWT_SECRET_KEY;
        application.jwtInstance = new jwtcfml.models.jwt();
        return true;
    }
}
