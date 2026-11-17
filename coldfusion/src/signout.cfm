<!---
    Sign out: ends the user's session and sends them to the sign-up page.
    Only signs out on a POST (the navbar's Sign out button), so a link
    on another site can't sign someone out just by loading this URL.
--->
<cfscript>
    if (cgi.request_method == "POST") {
        // Remove everything sign-in, sign-up and reset-password put in the session.
        // sessionInvalidate() alone left session.role behind, so users could get back in.
        for (key in ["role", "user_id", "role_choice_permitted", "timeZone",
                     "reset_test_user_id", "allow_reset_for_user_id"]) {
            structDelete(session, key);
        }

        // Then end the session and start a fresh one
        sessionInvalidate();

        location(url="/signup.cfm", addToken=false);
    }

    // Opened directly (GET): go back into the app
    location(url="/" & application.authSuccessRedirect, addToken=false);
</cfscript>