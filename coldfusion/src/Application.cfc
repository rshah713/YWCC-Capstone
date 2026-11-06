component {
    this.sessionManagement = true;
    this.sessionTimeout = createTimeSpan(1, 0, 0, 0);
    
    this.name = "MedManage";
    this.logoPath = "/assets/medical_management_logo.png";
    
    this.datasource = "medical_management_app";
    
    this.serialization.preserveCaseForStructKey = true;

    //had issues with nested files resolving jwtcfml relative path
    this.mappings["/jwtcfml"] = getDirectoryFromPath(getCurrentTemplatePath()) & "../modules/jwtcfml";

    public boolean function onApplicationStart() {
        application.softwareName = this.name;
        application.datasourceName = this.datasource;
        application.logoPath = this.logoPath;
        application.environmentSlug = server.system.environment.APP_ENV_SLUG;
        application.jitsiHost = server.system.environment.JITSI_HOSTNAME;
        
        //uiux logic
        application.authSuccessRedirect = "calendar-view/calendar.cfm"

        // using jwt for jitsi authentication
        application.jwtSecretKey = server.system.environment.JWT_SECRET_KEY;
        application.jwtInstance = new jwtcfml.models.jwt();
        
        return true;
    }

}
