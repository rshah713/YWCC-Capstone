component {
    this.timeZone = "UTC";
    this.sessionManagement = true;
    this.sessionTimeout = createTimeSpan(1, 0, 0, 0);
    
    this.name = "MedManage";
    this.logoPath = "/assets/medical_management_logo.png";
    
    this.datasource = "medical_management_app";
    
    this.serialization.preserveCaseForStructKey = true;

    //had issues with nested files resolving jwtcfml relative path
    this.mappings["/jwtcfml"] = getDirectoryFromPath(getCurrentTemplatePath()) & "../modules/jwtcfml";

    public string function formatUserDateTime(required date value, string mask = "mmm d, yyyy h:nn tt") {
        return dateTimeFormat(arguments.value, arguments.mask, session.timeZone);
    }

    public string function userToday() {
        return application.formatUserDateTime(now(), "yyyy-MM-dd");
    }

    public date function parseUserDate(required string value) {
        setTimeZone(session.timeZone);
        try {
            return parseDateTime(arguments.value);
        } finally {
            setTimeZone("UTC");
        }
    }

    public boolean function onApplicationStart() {
        application.formatUserDateTime = variables.formatUserDateTime;
        application.userToday = variables.userToday;
        application.parseUserDate = variables.parseUserDate;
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
        
        application.resendApiKey = server.system.environment.RESEND_API_KEY;

        // Email medication and meeting reminders when they are due (see tasks/send_reminders.cfm)
        registerReminderTask();
        
        return true;
    }

    // Creates (or updates) a ColdFusion scheduled task that runs
    // tasks/send_reminders.cfm on this server every 60 seconds.
    // Requires the ColdFusion scheduler package: box cfpm install scheduler
    private void function registerReminderTask() {
        try {
            cfschedule(
                action = "update",
                task = "MedManage - send medication reminders",
                operation = "HTTPRequest",
                url = "http://127.0.0.1:#cgi.server_port#/tasks/send_reminders.cfm",
                startDate = dateFormat(now(), "mm/dd/yyyy"),
                startTime = "00:00",
                interval = "60",
                requestTimeout = "60"
            );

            // If ColdFusion suspended the task earlier (for example after a blocked run), start it again
            cfschedule(action = "resume", task = "MedManage - send medication reminders");
        } catch (any e) {
            // Don't stop the app from starting if the scheduler isn't available
            writeLog(file="reminders", type="error", text="Could not register reminder task: #e.message#");
        }
    }

}
