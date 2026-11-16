<cfscript>
    // Don't let the browser save logged-in pages, so the Back button
    // can't show them after sign out
    cfheader(name="Cache-Control", value="no-store");

    // Blocks current page from building if not authorized with a non-empty role.
    // Logged-out users are sent to sign up (it links to sign in for existing users).
    if(!structKeyExists(session, "role")) {
        location(url="../signup.cfm", addToken=false); //relative url is relative to TEMPLATE, not the include location
    }
</cfscript>
