<div class="nav-top-box">
    <cfoutput>
        <a class="brand" href="/#application.authSuccessRedirect#">
            <img src="#application.logoPath#" alt="" />
            <span>#application.softwareName#</span>
        </a>
    </cfoutput>

    <cfif structKeyExists(session, "role") AND len(session.role)>
        <nav class="nav-links">
            <!--- Links for every logged-in user.
                  authSuccessRedirect is relative, so "/" is added to make it work from any folder. --->
            <cfoutput><a href="/#application.authSuccessRedirect#">Calendar</a></cfoutput>

            <cfif session.role EQ "patient">
                <!--- Patient links (Patient Intake + Medication Reminders) --->
                <a href="/patient/profile.cfm">My Profile</a>
                <a href="/patient/prescriptions.cfm">My Prescriptions</a>
                <a href="/patient/reminders.cfm">Reminders</a>
            <cfelseif session.role EQ "doctor">
                <!--- Doctor links: add doctor pages here (e.g. Patient Search, Prescription Entry) --->
                <a href="/doctor/patient-search.cfm">Patient Search</a>
                <a href="/doctor/prescription-entry.cfm">Prescription Entry</a>
                <a href="/doctor/schedule.cfm">Meeting Scheduler</a>
            </cfif>
        </nav>

        <div class="nav-end">
            <span class="workspace-label">
                <cfif session.role EQ "doctor">Doctor workspace<cfelseif session.role EQ "patient">Patient workspace</cfif>
            </span>
            <!--- Sign out (a POST form, so it can't be triggered by just visiting a link). --->
            <form class="signout-form" action="/signout.cfm" method="post">
                <button type="submit">Sign out</button>
            </form>
        </div>
    </cfif>
</div>
