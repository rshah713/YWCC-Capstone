<div class="nav-top-box">
    <cfoutput>
        <img class="nav-content-top" src="#application.logoPath#" />
        <p class="nav-content-top">#application.softwareName#</p>
    </cfoutput>

    <cfif structKeyExists(session, "role") AND len(session.role)>
        <nav class="nav-content-top">
            <!--- Links for every logged-in user --->
            <a href="/dashboard.cfm">Dashboard</a>

            <cfif session.role EQ "patient">
                <!--- Patient links (Patient Intake + Medication Reminders) --->
                | <a href="/patient/profile.cfm">My Profile</a>
                | <a href="/patient/prescriptions.cfm">My Prescriptions</a>
                | <a href="/patient/reminders.cfm">Reminders</a>
            <cfelseif session.role EQ "doctor">
                <!--- Doctor links: add doctor pages here (e.g. Patient Search, Prescription Entry) --->
            </cfif>
        </nav>
    </cfif>
</div>