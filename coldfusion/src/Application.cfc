component {
    this.sessionManagement = true;
    this.sessionTimeout = createTimeSpan(1, 0, 0, 0);
    
    this.name = "MedManage";
    this.logoPath = "/assets/medical_management_logo.png";
    
    this.datasource = "medical_management_app";
    
    this.serialization.preserveCaseForStructKey = true;

    public boolean function onApplicationStart() {
        application.softwareName = this.name;
        application.datasourceName = this.datasource;
        application.logoPath = this.logoPath;
        application.hostName = this.name;
        application.environmentSlug = server.system.environment.APP_ENV_SLUG;
        
        //uiux logic
        application.authSuccessRedirect = "calendar-view/calendar.cfm"
        
        return true;
    }

}
