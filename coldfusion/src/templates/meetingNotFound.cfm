<!--- Shown by meeting.cfm when the meeting is over, doesn't exist, or isn't this user's.
      Same layout as the other details pages: breadcrumb and back link at the top, then the message. --->
<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="sharedHTMLHead.cfm">
        <title>Telehealth Meeting</title>
    </head>

    <body>
        <cfinclude template="navbar.cfm">

        <cfoutput>
        <div class="page-read">
            <!--- Breadcrumb and back link --->
            <p class="crumb">Calendar / Telehealth / Meeting</p>
            <p><a class="back-link" href="/#application.authSuccessRedirect#">&larr; Back to calendar</a></p>

            <h1>Telehealth Meeting</h1>

            <p>This meeting isn't available. It may have ended, or it isn't on your schedule.</p>
        </div>
        </cfoutput>
    </body>
</html>
