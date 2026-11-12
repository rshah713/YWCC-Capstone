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
        <div class="auth auth-wide">
            <h1>Which workspace?</h1>
            <p class="muted">This account can sign in as a patient or a doctor. Pick one for this session.</p>

            <div class="role-choices">
                <a class="role-choice" href="?choice=patient">
                    <h3>Patient</h3>
                    <p>Appointments, prescriptions, and medication reminders.</p>
                    <span class="role-go">Continue as a patient</span>
                </a>
                <a class="role-choice" href="?choice=doctor">
                    <h3>Doctor</h3>
                    <p>Patient search, prescriptions, and the meeting schedule.</p>
                    <span class="role-go">Continue as a doctor</span>
                </a>
            </div>
        </div>
    </body>
</html>
