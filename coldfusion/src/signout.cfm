<cfscript>
    if (cgi.request_method == "POST") {
        sessionInvalidate();
        location(url="/signup.cfm", addToken=false);
    }

    // Opened directly (GET): go back into the app
    location(url="/" & application.authSuccessRedirect, addToken=false);
</cfscript>