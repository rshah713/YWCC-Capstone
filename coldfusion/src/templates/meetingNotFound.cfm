<!--- Shown by meeting.cfm when the meeting is over, doesn't exist, or isn't this user's.
      A normal page with the navbar and a way back, instead of a bare message. --->
<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="sharedHTMLHead.cfm">
        <title>Meeting not available</title>
    </head>

    <body>
        <cfinclude template="navbar.cfm">

        <cfoutput>
        <div class="page-read">
            <h1>This meeting isn't available</h1>
            <p>It may have ended, or it isn't on your schedule.</p>
            <p><a class="back-link" href="/#application.authSuccessRedirect#">&larr; Back to calendar</a></p>
        </div>
        </cfoutput>
    </body>
</html>
