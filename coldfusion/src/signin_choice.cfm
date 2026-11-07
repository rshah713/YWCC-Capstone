<cfscript>
    if(structKeyExists(session, "role") && session.role != "") {
        location(url=application.authSuccessRedirect, addToken=false);
    }

    if(structKeyExists(session, "user_id") && structKeyExists(session, "role_choice_permitted") && session.role_choice_permitted) {
        if(structKeyExists(url, "choice") && arrayContains(["doctor", "patient"], url.choice)) {
            user_id = session.user_id;
            timeZone = session.timeZone;
            structClear(session);
            session.timeZone = timeZone;
            session.user_id = user_id;
            session.role = url.choice;
            location(url=application.authSuccessRedirect, addToken=false);
        } //else fallthru and open ui
    } else {
        sessioninvalidate();
        location(url="signup.cfm", addToken=false);
    }
</cfscript>

<!DOCTYPE HTML>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
    </head>

    <body>
        <cfinclude template="templates/navbar.cfm">
        <div class="card">
            <h2>Today I'm a</h2>
            <p>Select which account you'd like to use for the current login session</p> <br />

            <cfoutput>
                <cfloop list="patient,doctor" index="roleChoice">                
                    <div>
                        <h4>#roleChoice#</h4>
                        <button onclick="window.location.href='?choice=#roleChoice#'">Continue as a #roleChoice#</button>
                    </div>
                </cfloop>
            </cfoutput>
        </div>
    </body>
</html>
