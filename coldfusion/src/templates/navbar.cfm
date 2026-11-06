<div class="nav-top-box">
    <cfoutput>
        <img class="nav-content-top" src="#application.logoPath#" />
        <p class="nav-content-top">#application.softwareName#</p>
    </cfoutput>

    <cfif structKeyExists(session, "role") AND len(session.role)>
        <nav class="nav-content-top">
            <!--- Links for every logged-in user.
                  authSuccessRedirect is relative, so "/" is added to make it work from any folder. --->
            <cfoutput><a href="/#application.authSuccessRedirect#">Calendar</a></cfoutput>

            <cfif session.role EQ "patient">
                <!--- Patient links (Patient Intake + Medication Reminders) --->
                | <a href="/patient/profile.cfm">My Profile</a>
                | <a href="/patient/prescriptions.cfm">My Prescriptions</a>
                | <a href="/patient/reminders.cfm">Reminders</a>
            <cfelseif session.role EQ "doctor">
                <!--- Doctor links: add doctor pages here (e.g. Patient Search, Prescription Entry) --->
                | <a href="/doctor/patient-search.cfm">Patient Search</a>
                | <a href="/doctor/prescription-entry.cfm">Prescription Entry</a>
                | <a href="/doctor/schedule.cfm">Meeting Scheduler</a>
            </cfif>
        </nav>

        <!--- Sign out (a POST form, so it can't be triggered by just visiting a link).
              margin-left: auto pushes it to the far right of the navbar. --->
        <form class="nav-content-top" action="/signout.cfm" method="post"
              style="margin-left: auto; margin-right: 1em; display: flex; align-items: center;">
            <button type="submit">Sign out</button>
        </form>
    </cfif>
</div>