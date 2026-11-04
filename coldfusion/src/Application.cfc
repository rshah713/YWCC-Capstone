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
        application.hostName = this.name;
        application.environmentSlug = server.system.environment.APP_ENV_SLUG;

        //uiux logic
        application.authSuccessRedirect = "calendar-view/calendar.cfm";

        // letting cf do session management
        // application.jwtSecretKey = server.system.environment.JWT_SECRET_KEY;
        // application.jwtInstance = new jwtcfml.models.jwt();
        
        return true;
    }
}
