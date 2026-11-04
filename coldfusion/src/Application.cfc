component {
    this.sessionManagement = true;
    this.sessionTimeout = createTimeSpan(1, 0, 0, 0);
    
    this.name = "MedManage";
    this.logoPath = "/assets/medical_management_logo.png";
    
    this.datasource = "medical_management_app";
    
    this.serialization.preserveCaseForStructKey = true;

    // CommandBox installs jwt-cfml outside the src webroot
    // This makes it accessible in the normal namespace
    this.mappings["/jwtcfml"] = expandPath("../modules/jwtcfml");

    public boolean function onApplicationStart() {
        application.softwareName = this.name;
        application.datasourceName = this.datasource;
        application.logoPath = this.logoPath;
        application.environmentSlug = server.system.environment.APP_ENV_SLUG;
        
        application.jitsiHost = server.system.environment.JITSI_HOSTNAME;
        
        // using jwt for jitsi authentication
        application.jwtSecretKey = server.system.environment.JWT_APP_SECRET;
        application.jwtInstance = new jwtcfml.models.jwt();
        
        return true;
    }
}
